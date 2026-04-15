unit tinytypes;

{$mode fpc}
{$H+}

interface

const
  MaxIdent   = 64;
  MaxSym     = 1024;
  MaxCode    = 65536;
  MaxData    = 4096;
  MaxStack   = 8192;
  MaxStrings = 512;

type
  TTokKind = (
    tkNone, tkEOF, tkIdent, tkNumber, tkString, tkCharLit,
    tkPlus, tkMinus, tkStar, tkSlash, tkPercent,
    tkLParen, tkRParen, tkComma, tkSemicolon, tkDot,
    tkColon,          { : (type annotation separator) }
    tkAssign,         { := }
    tkEQ,             { =  }
    tkNE,             { <> or != }
    tkLT, tkGT, tkLE, tkGE,
    tkBang,           { ! (alias for NOT prefix) }
    { keywords }
    tkProgram, tkBegin, tkEnd, tkVar, tkProcedure, tkFunction,
    tkIf, tkElse, tkEndIf, tkThen,
    tkWhile, tkEndWhile, tkDo,
    tkRead, tkWrite, tkWriteLn, tkHalt, tkReturn,
    tkAnd, tkOr, tkXor, tkNot,
    tkIntType, tkLongType, tkWordType, tkByteType, tkCharType,
    tkWriteCh, tkReadCh
  );

  TOpcode = (
    opHALT,
    opPUSH,
    opLOADG, opSTOREG,
    opLOADL, opSTOREL,
    opSTOREGB, opSTOREGW, opSTOREGC,  { narrowing global stores (8/16/char) }
    opSTORELB, opSTORELW, opSTORELC,  { narrowing local stores }
    opLOADGB,  opLOADGW,  opLOADGC,   { sign/zero-extending global loads }
    opLOADLB,  opLOADLW,  opLOADLC,
    opADD, opSUB, opMUL, opDIV, opMOD, opNEG,
    opAND, opOR, opXOR, opNOT,
    opCEQ, opCNE, opCLT, opCGT, opCLE, opCGE,
    opJMP, opJZ, opJNZ,
    opCALL, opCALLF, opENTER, opLEAVE, opRET, opRETV,
    opREAD, opWRITE, opWRITEI, opWRITELN, opPRINTS,
    opWRITECH, opREADCH
  );

  TSymKind = (skNone, skGlobal, skProc, skFunc, skParam, skLocal);

  TTypeTag = (ttByte, ttWord, ttLong, ttChar);

  TSymbol = record
    Name   : string[MaxIdent];
    Kind   : TSymKind;
    Typ    : TTypeTag;  { default ttLong; CHAR/BYTE/WORD for narrowed }
    Slot   : integer;   { global data slot, or frame offset for param/local }
    Addr   : integer;   { entry PC for proc/func }
    NParams: integer;
  end;

function TypeWidth(t: TTypeTag): integer;
function WiderType(a, b: TTypeTag): TTypeTag;
function IsNarrowing(fromT, toT: TTypeTag): boolean;

implementation

function TypeWidth(t: TTypeTag): integer;
begin
  case t of
    ttByte, ttChar: TypeWidth := 1;
    ttWord:         TypeWidth := 2;
    ttLong:         TypeWidth := 4;
  else             TypeWidth := 4;
  end;
end;

function WiderType(a, b: TTypeTag): TTypeTag;
begin
  if TypeWidth(a) >= TypeWidth(b) then WiderType := a
  else WiderType := b;
end;

function IsNarrowing(fromT, toT: TTypeTag): boolean;
begin
  IsNarrowing := TypeWidth(toT) < TypeWidth(fromT);
end;

end.
