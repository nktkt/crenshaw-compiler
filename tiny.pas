{--------------------------------------------------------------}
program Tiny10;
{ Chapters 10-15: The TINY 1.0 Compiler
  Full language:
    <program>  ::= PROGRAM <ident> <block> END
    <block>    ::= [<declaration>]* BEGIN [<statement>]* END
    <decl>     ::= VAR <ident> [=<expr>] [,<ident>[=<expr>]]*
    <stmt>     ::= <ident>=<bool-expr>
                 | IF <bool-expr> <block> [ELSE <block>] ENDIF
                 | WHILE <bool-expr> <block> ENDWHILE
                 | READ(<ident>[,<ident>]*)
                 | WRITE(<expr>[,<expr>]*)
  Multi-char idents/numbers, keyword table, whitespace, newlines.
  Emits 68000 assembly.
--------------------------------------------------------------}

const
   TAB = ^I;
   CR  = ^M;
   LF  = ^J;
   NKW    = 11;
   NKW1   = 12;

   KWlist : array [1..NKW] of string[8] =
     ('IF','ELSE','ENDIF','WHILE','ENDWHILE',
      'READ','WRITE','VAR','BEGIN','END','PROGRAM');
   { KWcode[1] = 'x' (not kw); KWcode[i+1] = code for KWlist[i]
     i=IF l=ELSE e=ENDIF w=WHILE E=ENDWHILE R=READ W=WRITE
     v=VAR b=BEGIN N=END p=PROGRAM }
   KWcode : string[NKW1] = 'xilewERWvbNp';

var Look  : char;
    Token : char;       { encoded token type }
    Value : string;     { text of current token }
    ST    : array ['A'..'Z'] of char;    { symbol table: ' ' or 'v' }
    LCount: integer;

{--------------------------------------------------------------}
{ Basic I/O and error utilities }
procedure GetChar; begin Read(Look); end;

procedure Error(s: string);
begin WriteLn; WriteLn(^G, 'Error: ', s, '.'); end;

procedure Abort(s: string); begin Error(s); Halt(1); end;

procedure Expected(s: string); begin Abort(s + ' Expected'); end;

procedure Undefined(n: string); begin Abort('Undefined Identifier ' + n); end;

procedure Duplicate(n: string); begin Abort('Duplicate Identifier ' + n); end;

{--------------------------------------------------------------}
{ Character classification }
function IsAlpha(c: char): boolean;
begin IsAlpha := UpCase(c) in ['A'..'Z']; end;

function IsDigit(c: char): boolean;
begin IsDigit := c in ['0'..'9']; end;

function IsAlNum(c: char): boolean;
begin IsAlNum := IsAlpha(c) or IsDigit(c); end;

function IsAddop(c: char): boolean;
begin IsAddop := c in ['+','-']; end;

function IsMulop(c: char): boolean;
begin IsMulop := c in ['*','/']; end;

function IsOrop(c: char): boolean;
begin IsOrop := c in ['|','~']; end;

function IsRelop(c: char): boolean;
begin IsRelop := c in ['=','#','<','>']; end;

function IsWhite(c: char): boolean;
begin IsWhite := c in [' ', TAB]; end;

procedure SkipWhite;
begin while IsWhite(Look) do GetChar; end;

procedure Fin;
begin
   if Look = CR then GetChar;
   if Look = LF then GetChar;
   SkipWhite;
end;

{--------------------------------------------------------------}
{ Symbol table }
function InTable(n: char): boolean;
begin InTable := ST[n] <> ' '; end;

procedure CheckTable(n: char);
begin if not InTable(n) then Undefined(n); end;

procedure CheckDup(n: char);
begin if InTable(n) then Duplicate(n); end;

procedure AddEntry(n, t: char);
begin CheckDup(n); ST[n] := t; end;

{--------------------------------------------------------------}
{ Keyword lookup }
function Lookup(s: string; n: integer): integer;
var i: integer; found: boolean;
begin
   found := false; i := n;
   while (i > 0) and not found do begin
      if s = KWlist[i] then found := true
      else Dec(i);
   end;
   Lookup := i;
end;

{--------------------------------------------------------------}
{ Scanner }
procedure GetName;
var k: integer;
begin
   while Look = LF do Fin;
   if not IsAlpha(Look) then Expected('Name');
   Value := '';
   while IsAlNum(Look) do begin
      Value := Value + UpCase(Look);
      GetChar;
   end;
   k := Lookup(Value, NKW);
   Token := KWcode[k + 1];
   SkipWhite;
end;

procedure GetNum;
begin
   if not IsDigit(Look) then Expected('Integer');
   Value := '';
   while IsDigit(Look) do begin
      Value := Value + Look;
      GetChar;
   end;
   Token := '#';
   SkipWhite;
end;

procedure MatchString(s: string);
begin
   if Value <> s then Expected('''' + s + '''');
end;

{--------------------------------------------------------------}
{ Code generation helpers }
procedure Emit(s: string); begin Write(TAB, s); end;
procedure EmitLn(s: string); begin Emit(s); WriteLn; end;

function NewLabel: string;
var s: string;
begin Str(LCount, s); NewLabel := 'L' + s; Inc(LCount); end;

procedure PostLabel(L: string); begin WriteLn(L, ':'); end;

{--------------------------------------------------------------}
{ Code emitters (68000) }
procedure Header;
begin WriteLn('WARMST', TAB, 'EQU $A01E'); end;

procedure Prolog;
begin
   PostLabel('MAIN');
end;

procedure Epilog;
begin
   EmitLn('DC WARMST');
   EmitLn('END MAIN');
end;

procedure Clear;    begin EmitLn('CLR D0'); end;
procedure Negate;   begin EmitLn('NEG D0'); end;
procedure NotIt;    begin EmitLn('NOT D0'); end;
procedure LoadConst(n: string); begin Emit('MOVE #'); WriteLn(n, ',D0'); end;
procedure LoadVar(Name: char);
begin
   if not InTable(Name) then Undefined(Name);
   Emit('MOVE '); WriteLn(Name, '(PC),D0');
end;
procedure Push;     begin EmitLn('MOVE D0,-(SP)'); end;
procedure PopAdd;   begin EmitLn('ADD (SP)+,D0'); end;
procedure PopSub;   begin EmitLn('SUB (SP)+,D0'); Negate; end;
procedure PopMul;   begin EmitLn('MULS (SP)+,D0'); end;
procedure PopDiv;
begin
   EmitLn('MOVE (SP)+,D7');
   EmitLn('EXT.L D7');
   EmitLn('DIVS D0,D7');
   EmitLn('MOVE D7,D0');
end;
procedure PopAnd;   begin EmitLn('AND (SP)+,D0'); end;
procedure PopOr;    begin EmitLn('OR (SP)+,D0'); end;
procedure PopXor;   begin EmitLn('EOR (SP)+,D0'); end;
procedure PopCompare; begin EmitLn('CMP (SP)+,D0'); end;
procedure SetEqual;
begin EmitLn('SEQ D0'); EmitLn('EXT D0'); end;
procedure SetNEqual;
begin EmitLn('SNE D0'); EmitLn('EXT D0'); end;
procedure SetGreater;
begin EmitLn('SLT D0'); EmitLn('EXT D0'); end;
procedure SetLess;
begin EmitLn('SGT D0'); EmitLn('EXT D0'); end;

procedure Store(Name: char);
begin
   if not InTable(Name) then Undefined(Name);
   EmitLn('LEA ' + Name + '(PC),A0');
   EmitLn('MOVE D0,(A0)');
end;

procedure Branch(L: string);     begin EmitLn('BRA ' + L); end;
procedure BranchFalse(L: string);begin EmitLn('TST D0'); EmitLn('BEQ ' + L); end;

procedure ReadVar;
begin
   EmitLn('BSR READ');
   Store(Value[1]);
end;

procedure WriteIt;
begin EmitLn('BSR WRITE'); end;

{--------------------------------------------------------------}
{ Declarations — allocate storage }
procedure AllocVar(Name: char);
begin
   if InTable(Name) then Duplicate(Name);
   ST[Name] := 'v';
   WriteLn(Name, ':', TAB, 'DC 0');
end;

procedure Decl;
begin
   GetName;
   AllocVar(Value[1]);
   while Token = ',' do begin
      { not implemented — single decl per VAR line }
      GetChar;
      GetName;
      AllocVar(Value[1]);
   end;
end;

procedure TopDecls;
begin
   while Token = 'v' do begin
      GetName;  { variable name }
      AllocVar(Value[1]);
      while Look = ',' do begin
         GetChar;
         SkipWhite;
         GetName;
         AllocVar(Value[1]);
      end;
      while Look = LF do Fin;
      GetName;  { next token: either VAR again or BEGIN }
   end;
end;

{--------------------------------------------------------------}
{ Forward declarations }
procedure BoolExpression; forward;
procedure Block; forward;

{--------------------------------------------------------------}
{ Expressions }
procedure Expression; forward;

procedure Factor;
begin
   if Look = '(' then begin
      GetChar; SkipWhite;
      BoolExpression;
      if Look <> ')' then Expected(')');
      GetChar; SkipWhite;
   end
   else if IsAlpha(Look) then begin
      GetName;
      LoadVar(Value[1]);
   end
   else begin
      GetNum;
      LoadConst(Value);
   end;
end;

procedure Multiply;
begin GetChar; SkipWhite; Factor; PopMul; end;

procedure Divide;
begin GetChar; SkipWhite; Factor; PopDiv; end;

procedure Term;
begin
   Factor;
   while IsMulop(Look) do begin
      Push;
      case Look of
         '*': Multiply;
         '/': Divide;
      end;
   end;
end;

procedure Add;
begin GetChar; SkipWhite; Term; PopAdd; end;

procedure Subtract;
begin GetChar; SkipWhite; Term; PopSub; end;

procedure Expression;
begin
   if IsAddop(Look) then Clear
   else Term;
   while IsAddop(Look) do begin
      Push;
      case Look of
         '+': Add;
         '-': Subtract;
      end;
   end;
end;

{--------------------------------------------------------------}
{ Relations }
procedure Equal;
begin GetChar; SkipWhite; Expression; PopCompare; SetEqual; end;

procedure NotEqual;
begin GetChar; SkipWhite; Expression; PopCompare; SetNEqual; end;

procedure Less;
begin GetChar; SkipWhite; Expression; PopCompare; SetLess; end;

procedure Greater;
begin GetChar; SkipWhite; Expression; PopCompare; SetGreater; end;

procedure Relation;
begin
   Expression;
   if IsRelop(Look) then begin
      Push;
      case Look of
         '=': Equal;
         '#': NotEqual;
         '<': Less;
         '>': Greater;
      end;
   end;
end;

{--------------------------------------------------------------}
{ Boolean expressions }
procedure NotFactor;
begin
   if Look = '!' then begin GetChar; SkipWhite; Relation; NotIt; end
   else Relation;
end;

procedure BoolTerm;
begin
   NotFactor;
   while Look = '&' do begin
      Push;
      GetChar; SkipWhite;
      NotFactor;
      PopAnd;
   end;
end;

procedure BoolOr;
begin GetChar; SkipWhite; BoolTerm; PopOr; end;

procedure BoolXor;
begin GetChar; SkipWhite; BoolTerm; PopXor; end;

procedure BoolExpression;
begin
   BoolTerm;
   while IsOrop(Look) do begin
      Push;
      case Look of
         '|': BoolOr;
         '~': BoolXor;
      end;
   end;
end;

{--------------------------------------------------------------}
{ Statements }
procedure Assignment;
var Name: char;
begin
   Name := Value[1];
   if not InTable(Name) then Undefined(Name);
   if Look <> '=' then Expected('=');
   GetChar; SkipWhite;
   BoolExpression;
   Store(Name);
end;

procedure DoIf;
var L1, L2: string;
begin
   BoolExpression;
   L1 := NewLabel; L2 := L1;
   BranchFalse(L1);
   Block;
   if Token = 'l' then begin
      L2 := NewLabel;
      Branch(L2);
      PostLabel(L1);
      Block;
   end;
   PostLabel(L2);
   MatchString('ENDIF');
end;

procedure DoWhile;
var L1, L2: string;
begin
   L1 := NewLabel; L2 := NewLabel;
   PostLabel(L1);
   BoolExpression;
   BranchFalse(L2);
   Block;
   MatchString('ENDWHILE');
   Branch(L1);
   PostLabel(L2);
end;

procedure DoRead;
begin
   if Look <> '(' then Expected('(');
   GetChar; SkipWhite;
   GetName;
   if not InTable(Value[1]) then Undefined(Value[1]);
   ReadVar;
   while Look = ',' do begin
      GetChar; SkipWhite;
      GetName;
      if not InTable(Value[1]) then Undefined(Value[1]);
      ReadVar;
   end;
   if Look <> ')' then Expected(')');
   GetChar; SkipWhite;
end;

procedure DoWrite;
begin
   if Look <> '(' then Expected('(');
   GetChar; SkipWhite;
   Expression;
   WriteIt;
   while Look = ',' do begin
      GetChar; SkipWhite;
      Expression;
      WriteIt;
   end;
   if Look <> ')' then Expected(')');
   GetChar; SkipWhite;
end;

procedure Block;
begin
   GetName;
   while not (Token in ['e','l','E','N']) do begin
      case Token of
         'i': DoIf;
         'w': DoWhile;
         'R': DoRead;
         'W': DoWrite;
         else Assignment;
      end;
      while Look = LF do Fin;
      GetName;
   end;
end;

{--------------------------------------------------------------}
{ Top-level program parse }
procedure Prog;
begin
   GetName;
   MatchString('PROGRAM');
   Header;
   while Look = LF do Fin;
   GetName;    { program name, ignored }
   while Look = LF do Fin;
   GetName;    { VAR or BEGIN }
   TopDecls;
   MatchString('BEGIN');
   Prolog;
   Block;
   MatchString('END');
   Epilog;
end;

procedure Init;
var c: char;
begin
   LCount := 0;
   for c := 'A' to 'Z' do ST[c] := ' ';
   GetChar;
   SkipWhite;
   while Look = LF do Fin;
end;

begin
   Init;
   Prog;
end.
