program tiny2;

{$mode fpc}
{$H+}

uses SysUtils, tinytypes, scanner, symtab, codegen, vm;

var
  FrameLocals  : integer;  { count of locals + params stored for current proc }
  InFunction   : boolean;  { currently parsing a FUNCTION body }
  CurrRetType  : TTypeTag; { current function return type }
  CurrNParams  : integer;  { current proc/func nparams, for RETURN codegen }
  LastExprType : TTypeTag; { result type of the most recently parsed expression }

procedure ParseError(const msg: string); forward;
procedure ParseExpression; forward;
procedure ParseBlock; forward;
procedure WarnNarrow(srcT, dstT: TTypeTag); forward;

procedure ParseError(const msg: string);
begin
  WriteLn(ErrOutput, 'Parse error [line ', Line, ' tok "', TokStr, '"]: ', msg);
  Halt(1);
end;

procedure ExpectIdent;
begin
  if Token <> tkIdent then ParseError('expected identifier');
end;

{ compute param frame offset given index i (0-based) and total nparams
  Layout relative to FP (after ENTER):
     [param0][param1]...[param(n-1)][retAddr][savedFP][local0][local1]...
       FP-2-n  FP-1-n      FP-3      FP-2      FP-1     FP+0    FP+1
  So param i offset = -(nparams + 2) + i
  Local i offset = i
}

procedure EmitLoadVar(sidx: integer);
var s: TSymbol;
    isGlobal: boolean;
begin
  s := Sym[sidx];
  isGlobal := s.Kind = skGlobal;
  if (s.Kind <> skGlobal) and (s.Kind <> skParam) and (s.Kind <> skLocal) then
    ParseError('cannot load symbol ' + s.Name);
  case s.Typ of
    ttLong:
      if isGlobal then EmitOpArg(opLOADG, s.Slot)
      else             EmitOpArg(opLOADL, s.Slot);
    ttWord:
      if isGlobal then EmitOpArg(opLOADGW, s.Slot)
      else             EmitOpArg(opLOADLW, s.Slot);
    ttByte:
      if isGlobal then EmitOpArg(opLOADGB, s.Slot)
      else             EmitOpArg(opLOADLB, s.Slot);
    ttChar:
      if isGlobal then EmitOpArg(opLOADGC, s.Slot)
      else             EmitOpArg(opLOADLC, s.Slot);
  end;
end;

procedure EmitStoreVar(sidx: integer);
var s: TSymbol;
    isGlobal: boolean;
begin
  s := Sym[sidx];
  isGlobal := s.Kind = skGlobal;
  if (s.Kind <> skGlobal) and (s.Kind <> skParam) and (s.Kind <> skLocal) then
    ParseError('cannot store symbol ' + s.Name);
  case s.Typ of
    ttLong:
      if isGlobal then EmitOpArg(opSTOREG, s.Slot)
      else             EmitOpArg(opSTOREL, s.Slot);
    ttWord:
      if isGlobal then EmitOpArg(opSTOREGW, s.Slot)
      else             EmitOpArg(opSTORELW, s.Slot);
    ttByte:
      if isGlobal then EmitOpArg(opSTOREGB, s.Slot)
      else             EmitOpArg(opSTORELB, s.Slot);
    ttChar:
      if isGlobal then EmitOpArg(opSTOREGC, s.Slot)
      else             EmitOpArg(opSTORELC, s.Slot);
  end;
end;

procedure ParseFactor;
var
  sidx: integer;
  name: string;
  nargs: integer;
begin
  if AcceptTok(tkLParen) then
  begin
    ParseExpression;
    ExpectTok(tkRParen);
    exit;
  end;
  if Token = tkNumber then
  begin
    EmitOpArg(opPUSH, TokNum);
    LastExprType := ttLong;
    NextTok;
    exit;
  end;
  if Token = tkCharLit then
  begin
    EmitOpArg(opPUSH, TokNum);
    LastExprType := ttChar;
    NextTok;
    exit;
  end;
  if AcceptTok(tkMinus) then
  begin
    ParseFactor;
    EmitOp(opNEG);
    LastExprType := ttLong;
    exit;
  end;
  if AcceptTok(tkPlus) then
  begin
    ParseFactor;
    exit;
  end;
  if AcceptTok(tkNot) or AcceptTok(tkBang) then
  begin
    ParseFactor;
    EmitOp(opNOT);
    LastExprType := ttLong;
    exit;
  end;
  if Token = tkIdent then
  begin
    name := TokStr;
    NextTok;
    sidx := FindSym(name);
    if sidx < 0 then ParseError('undefined: ' + name);
    if Sym[sidx].Kind = skProc then
      ParseError('procedure cannot be used as value: ' + name);
    if Sym[sidx].Kind = skFunc then
    begin
      EmitOpArg(opPUSH, 0);     { return value slot }
      ExpectTok(tkLParen);
      nargs := 0;
      if Token <> tkRParen then
      begin
        ParseExpression;
        Inc(nargs);
        while AcceptTok(tkComma) do
        begin
          ParseExpression;
          Inc(nargs);
        end;
      end;
      ExpectTok(tkRParen);
      if nargs <> Sym[sidx].NParams then
        ParseError('arg count mismatch for function ' + name);
      EmitOpArg(opCALLF, Sym[sidx].Addr);
      LastExprType := Sym[sidx].Typ;
      exit;
    end;
    EmitLoadVar(sidx);
    LastExprType := Sym[sidx].Typ;
    exit;
  end;
  ParseError('expected factor');
end;

procedure ParseTerm;
var lhs: TTypeTag;
begin
  ParseFactor;
  while (Token = tkStar) or (Token = tkSlash) or (Token = tkPercent) do
  begin
    lhs := LastExprType;
    if AcceptTok(tkStar) then
    begin
      ParseFactor;
      EmitOp(opMUL);
    end
    else if AcceptTok(tkSlash) then
    begin
      ParseFactor;
      EmitOp(opDIV);
    end
    else if AcceptTok(tkPercent) then
    begin
      ParseFactor;
      EmitOp(opMOD);
    end;
    LastExprType := WiderType(lhs, LastExprType);
  end;
end;

procedure ParseAddExpr;
var lhs: TTypeTag;
begin
  ParseTerm;
  while (Token = tkPlus) or (Token = tkMinus) do
  begin
    lhs := LastExprType;
    if AcceptTok(tkPlus) then
    begin
      ParseTerm;
      EmitOp(opADD);
    end
    else if AcceptTok(tkMinus) then
    begin
      ParseTerm;
      EmitOp(opSUB);
    end;
    LastExprType := WiderType(lhs, LastExprType);
  end;
end;

procedure ParseRel;
var tk: TTokKind;
begin
  ParseAddExpr;
  if Token in [tkEQ, tkNE, tkLT, tkGT, tkLE, tkGE] then
  begin
    tk := Token;
    NextTok;
    ParseAddExpr;
    case tk of
      tkEQ: EmitOp(opCEQ);
      tkNE: EmitOp(opCNE);
      tkLT: EmitOp(opCLT);
      tkGT: EmitOp(opCGT);
      tkLE: EmitOp(opCLE);
      tkGE: EmitOp(opCGE);
    end;
    LastExprType := ttLong;
  end;
end;

{ Short-circuit AND:
    eval a
    JZ   false_label   (pops a; if 0, jump)
    eval b
    JZ   false_label
    PUSH 1
    JMP  end_label
  false_label: PUSH 0
  end_label: }
{ Short-circuit AND: chain the JZ backpatches through the code itself
  so we don't need a scratch array. The chain head is stored in the arg
  slot of each emitted JZ; when we patch, we walk the chain.
  Sentinel: -1 = end of chain. }
procedure PatchChain(head: integer);
var nxt, here: integer;
begin
  here := CurrPos;
  while head >= 0 do
  begin
    nxt := Code[head];
    Code[head] := here;
    head := nxt;
  end;
end;

procedure ParseAnd;
var
  falseChain, slot, endSlot: integer;
begin
  slot := 0; endSlot := 0;
  ParseRel;
  falseChain := -1;
  while AcceptTok(tkAnd) do
  begin
    EmitJump(opJZ, slot);
    Code[slot] := falseChain;
    falseChain := slot;
    ParseRel;
  end;
  if falseChain >= 0 then
  begin
    EmitJump(opJZ, slot);
    Code[slot] := falseChain;
    falseChain := slot;
    EmitOpArg(opPUSH, 1);
    EmitJump(opJMP, endSlot);
    PatchChain(falseChain);
    EmitOpArg(opPUSH, 0);
    PatchHere(endSlot);
  end;
end;

{ Short-circuit OR (and eager XOR):
    eval a
    JNZ true_label
    eval b
    JNZ true_label
    PUSH 0
    JMP end
  true: PUSH 1
  end:
}
procedure ParseExpression;
var
  trueChain, slot, endSlot: integer;
  sawOr: boolean;
begin
  slot := 0; endSlot := 0;
  ParseAnd;
  trueChain := -1;
  sawOr := False;
  while (Token = tkOr) or (Token = tkXor) do
  begin
    if Token = tkXor then
    begin
      NextTok;
      ParseAnd;
      EmitOp(opXOR);
    end
    else
    begin
      NextTok;
      sawOr := True;
      EmitJump(opJNZ, slot);
      Code[slot] := trueChain;
      trueChain := slot;
      ParseAnd;
    end;
  end;
  if sawOr then
  begin
    EmitJump(opJNZ, slot);
    Code[slot] := trueChain;
    trueChain := slot;
    EmitOpArg(opPUSH, 0);
    EmitJump(opJMP, endSlot);
    PatchChain(trueChain);
    EmitOpArg(opPUSH, 1);
    PatchHere(endSlot);
  end;
end;

procedure ParseProcCallStmt(sidx: integer);
var
  nargs: integer;
  sp: TSymbol;
begin
  sp := Sym[sidx];
  ExpectTok(tkLParen);
  nargs := 0;
  if Token <> tkRParen then
  begin
    ParseExpression;
    Inc(nargs);
    while AcceptTok(tkComma) do
    begin
      ParseExpression;
      Inc(nargs);
    end;
  end;
  ExpectTok(tkRParen);
  if nargs <> sp.NParams then
    ParseError('arg count mismatch for ' + sp.Name);
  EmitOpArg(opCALL, sp.Addr);
end;

procedure ParseAssignOrCall;
var
  name: string;
  sidx: integer;
begin
  ExpectIdent;
  name := TokStr;
  NextTok;
  sidx := FindSym(name);
  if sidx < 0 then ParseError('undefined: ' + name);
  if Sym[sidx].Kind = skProc then
  begin
    ParseProcCallStmt(sidx);
    exit;
  end;
  if Sym[sidx].Kind = skFunc then
    ParseError('cannot assign to function: ' + name);
  ExpectTok(tkAssign);
  ParseExpression;
  WarnNarrow(LastExprType, Sym[sidx].Typ);
  EmitStoreVar(sidx);
end;

procedure ParseIf;
var
  jzSlot, jmpSlot: integer;
begin
  jzSlot := 0; jmpSlot := 0;
  NextTok; { consume IF }
  ParseExpression;
  AcceptTok(tkThen); { optional }
  EmitJump(opJZ, jzSlot);
  ParseBlock;
  if AcceptTok(tkElse) then
  begin
    EmitJump(opJMP, jmpSlot);
    PatchHere(jzSlot);
    ParseBlock;
    PatchHere(jmpSlot);
  end
  else
    PatchHere(jzSlot);
  ExpectTok(tkEndIf);
end;

procedure ParseWhile;
var
  loopTop, jzSlot: integer;
begin
  jzSlot := 0;
  NextTok; { consume WHILE }
  loopTop := CurrPos;
  ParseExpression;
  AcceptTok(tkDo);
  EmitJump(opJZ, jzSlot);
  ParseBlock;
  EmitOpArg(opJMP, loopTop);
  PatchHere(jzSlot);
  ExpectTok(tkEndWhile);
end;

procedure ParseRead;
var
  sidx: integer;
  name: string;
begin
  NextTok; { READ }
  ExpectTok(tkLParen);
  ExpectIdent;
  name := TokStr; NextTok;
  sidx := FindSym(name);
  if sidx < 0 then ParseError('undefined: ' + name);
  EmitOp(opREAD);
  EmitStoreVar(sidx);
  while AcceptTok(tkComma) do
  begin
    ExpectIdent;
    name := TokStr; NextTok;
    sidx := FindSym(name);
    if sidx < 0 then ParseError('undefined: ' + name);
    EmitOp(opREAD);
    EmitStoreVar(sidx);
  end;
  ExpectTok(tkRParen);
end;

{ Common helper: parse a (possibly empty) (arg, arg, ...) list for WRITE/WRITELN.
  Args are concatenated with no separator. }
procedure ParseWriteArgList;
var sidx: integer;
begin
  if not AcceptTok(tkLParen) then exit;
  if AcceptTok(tkRParen) then exit;
  while True do
  begin
    if Token = tkString then
    begin
      sidx := AddString(TokStr);
      EmitOpArg(opPRINTS, sidx);
      NextTok;
    end
    else
    begin
      ParseExpression;
      EmitOp(opWRITE);  { WRITE opcode now prints without newline }
    end;
    if not AcceptTok(tkComma) then break;
  end;
  ExpectTok(tkRParen);
end;

procedure ParseWriteStmt;
begin
  NextTok; { WRITE }
  ParseWriteArgList;
  { no trailing newline }
end;

procedure ParseWriteLnStmt;
begin
  NextTok; { WRITELN }
  ParseWriteArgList;
  EmitOp(opWRITELN);
end;

procedure ParseWriteChStmt;
begin
  NextTok; { WRITECH }
  ExpectTok(tkLParen);
  ParseExpression;
  EmitOp(opWRITECH);
  ExpectTok(tkRParen);
end;

procedure ParseReadChStmt;
var
  sidx: integer;
  name: string;
begin
  NextTok; { READCH }
  ExpectTok(tkLParen);
  ExpectIdent;
  name := TokStr; NextTok;
  sidx := FindSym(name);
  if sidx < 0 then ParseError('undefined: ' + name);
  EmitOp(opREADCH);
  EmitStoreVar(sidx);
  while AcceptTok(tkComma) do
  begin
    ExpectIdent;
    name := TokStr; NextTok;
    sidx := FindSym(name);
    if sidx < 0 then ParseError('undefined: ' + name);
    EmitOp(opREADCH);
    EmitStoreVar(sidx);
  end;
  ExpectTok(tkRParen);
end;

procedure ParseReturnStmt;
begin
  NextTok; { RETURN }
  if not InFunction then
    ParseError('RETURN outside FUNCTION');
  ParseExpression;
  { opRETV alone handles: pop value, discard locals, pop savedFP, pop retAddr,
    discard nparams args, write value into placeholder. }
  EmitOpArg(opRETV, CurrNParams);
end;

procedure ParseStatement;
begin
  case Token of
    tkIdent:    ParseAssignOrCall;
    tkIf:       ParseIf;
    tkWhile:    ParseWhile;
    tkRead:     ParseRead;
    tkWrite:    ParseWriteStmt;
    tkWriteLn:  ParseWriteLnStmt;
    tkWriteCh:  ParseWriteChStmt;
    tkReadCh:   ParseReadChStmt;
    tkReturn:   ParseReturnStmt;
    tkHalt:     begin NextTok; EmitOp(opHALT); end;
  else
    ParseError('unexpected token in statement: ' + TokStr);
  end;
  AcceptTok(tkSemicolon);
end;

procedure ParseBlock;
begin
  while not (Token in [tkEnd, tkEndIf, tkEndWhile, tkElse, tkEOF]) do
    ParseStatement;
end;

procedure WarnNarrow(srcT, dstT: TTypeTag);
const
  TTname: array[TTypeTag] of string[8] = ('BYTE','WORD','LONG','CHAR');
begin
  if IsNarrowing(srcT, dstT) then
    WriteLn(ErrOutput, 'line ', Line, ': warning: narrowing assignment (',
            TTname[srcT], ' -> ', TTname[dstT], ')');
end;

function ParseTypeKeyword: TTypeTag;
begin
  if AcceptTok(tkIntType) or AcceptTok(tkLongType) then
    ParseTypeKeyword := ttLong
  else if AcceptTok(tkWordType) then
    ParseTypeKeyword := ttWord
  else if AcceptTok(tkByteType) then
    ParseTypeKeyword := ttByte
  else if AcceptTok(tkCharType) then
    ParseTypeKeyword := ttChar
  else
  begin
    ParseError('expected INT/LONG/WORD/BYTE/CHAR');
    ParseTypeKeyword := ttLong;
  end;
end;

function ParseOptionalTypeAnnotation: TTypeTag;
begin
  ParseOptionalTypeAnnotation := ttLong;
  if AcceptTok(tkColon) then
    ParseOptionalTypeAnnotation := ParseTypeKeyword;
end;

procedure ParseVarDecl;
var
  name: string;
  sidx: integer;
  tt  : TTypeTag;
begin
  NextTok; { consume VAR }
  while True do
  begin
    ExpectIdent;
    name := TokStr; NextTok;
    sidx := AddVar(name);
    tt := ParseOptionalTypeAnnotation;
    Sym[sidx].Typ := tt;
    if AcceptTok(tkAssign) then
    begin
      ParseExpression;
      WarnNarrow(LastExprType, Sym[sidx].Typ);
      EmitStoreVar(sidx);
    end;
    if not AcceptTok(tkComma) then break;
  end;
  AcceptTok(tkSemicolon);
end;

procedure ParseLocalVarDecl;
var
  name: string;
  sidx: integer;
  tt  : TTypeTag;
begin
  NextTok; { consume VAR }
  while True do
  begin
    ExpectIdent;
    name := TokStr; NextTok;
    sidx := AddLocal(name, FrameLocals);
    Inc(FrameLocals);
    tt := ParseOptionalTypeAnnotation;
    Sym[sidx].Typ := tt;
    if AcceptTok(tkAssign) then
    begin
      ParseExpression;
      WarnNarrow(LastExprType, Sym[sidx].Typ);
      EmitStoreVar(sidx);
    end;
    if not AcceptTok(tkComma) then break;
  end;
  AcceptTok(tkSemicolon);
end;

{ Parse a PROCEDURE or FUNCTION declaration.
    PROCEDURE name(params) [;] (VAR locals)* BEGIN body END
    FUNCTION  name(params) : type [;] (VAR locals)* BEGIN body END }
procedure ParseCallable(isFunc: boolean);
var
  name: string;
  entry, skipSlot, enterSlot: integer;
  nparams, i: integer;
  paramNames: array[0..63] of string;
  procSym: integer;
  retType: TTypeTag;
begin
  skipSlot := 0; enterSlot := 0;
  NextTok; { consume PROCEDURE or FUNCTION }
  ExpectIdent;
  name := TokStr; NextTok;

  EmitJump(opJMP, skipSlot);
  entry := CurrPos;

  ExpectTok(tkLParen);
  nparams := 0;
  if Token <> tkRParen then
  begin
    ExpectIdent;
    paramNames[nparams] := TokStr;
    Inc(nparams);
    NextTok;
    while AcceptTok(tkComma) do
    begin
      ExpectIdent;
      paramNames[nparams] := TokStr;
      Inc(nparams);
      NextTok;
    end;
  end;
  ExpectTok(tkRParen);

  retType := ttLong;
  if isFunc then
  begin
    ExpectTok(tkColon);
    retType := ParseTypeKeyword;
  end;
  AcceptTok(tkSemicolon);

  if isFunc then
    procSym := AddFunc(name, entry, retType)
  else
    procSym := AddProc(name, entry);
  Sym[procSym].NParams := nparams;

  EnterScope;
  InFunction := isFunc;
  CurrRetType := retType;
  CurrNParams := nparams;
  FrameLocals := 0;
  for i := 0 to nparams - 1 do
    AddParam(paramNames[i], -(nparams + 2) + i);

  EmitOp(opENTER);
  enterSlot := CurrPos;
  Code[CPos] := 0;
  Inc(CPos);

  while Token = tkVar do
    ParseLocalVarDecl;

  ExpectTok(tkBegin);
  ParseBlock;
  ExpectTok(tkEnd);
  AcceptTok(tkSemicolon);

  Code[enterSlot] := FrameLocals;

  { Fall-through epilogue in case control reaches end-of-body }
  if isFunc then
  begin
    EmitOpArg(opPUSH, 0);
    EmitOpArg(opRETV, nparams);
  end
  else
  begin
    EmitOp(opLEAVE);
    EmitOpArg(opRET, nparams);
  end;

  LeaveScope;
  InFunction := False;

  PatchHere(skipSlot);
end;

procedure ParseProcDecl;
begin
  ParseCallable(False);
end;

procedure ParseFuncDecl;
begin
  ParseCallable(True);
end;

procedure ParseProgram;
begin
  ExpectTok(tkProgram);
  ExpectIdent;
  NextTok; { program name }
  AcceptTok(tkSemicolon);

  while (Token = tkVar) or (Token = tkProcedure) or (Token = tkFunction) do
  begin
    if Token = tkVar then ParseVarDecl
    else if Token = tkProcedure then ParseProcDecl
    else ParseFuncDecl;
  end;

  ExpectTok(tkBegin);
  ParseBlock;
  ExpectTok(tkEnd);
  AcceptTok(tkDot);
  EmitOp(opHALT);
end;

var
  fname: string;
begin
  if ParamCount < 1 then
  begin
    WriteLn(ErrOutput, 'usage: tiny2 <source.tny>');
    Halt(1);
  end;
  fname := ParamStr(1);
  InitSymtab;
  InitCodegen;
  InitScanner(fname);
  InFunction := False;
  CurrRetType := ttLong;
  if CurrRetType = ttLong then ; { used to silence note }
  FrameLocals := 0;
  CurrNParams := 0;
  LastExprType := ttLong;
  ParseProgram;
  Execute;
end.
