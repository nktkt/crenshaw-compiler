{--------------------------------------------------------------}
program Boolean_;
{ Chapter 6: Boolean Expressions
  Precedence (lowest to highest):
     BoolExpression  ::= BoolTerm [<orop> BoolTerm]*   orop: | ~
     BoolTerm        ::= NotFactor [& NotFactor]*
     NotFactor       ::= [!] BoolFactor
     BoolFactor      ::= <bool literal> | Relation
     Relation        ::= Expression [<relop> Expression]
                         relop: = # < >
  Integrates arithmetic expression (Ch2-3) + control (Ch5).    }
{--------------------------------------------------------------}

var Look  : char;
    LCount: integer;

procedure GetChar; begin Read(Look); end;

procedure Error(s: string);
begin WriteLn; WriteLn(^G, 'Error: ', s, '.'); end;

procedure Abort(s: string); begin Error(s); Halt; end;

procedure Expected(s: string); begin Abort(s + ' Expected'); end;

procedure Match(x: char);
begin
   if Look = x then GetChar
   else Expected('''' + x + '''');
end;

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

function IsBoolean(c: char): boolean;
begin IsBoolean := UpCase(c) in ['T','F']; end;

function GetName: char;
begin
   if not IsAlpha(Look) then Expected('Name');
   GetName := UpCase(Look);
   GetChar;
end;

function GetNum: char;
begin
   if not IsDigit(Look) then Expected('Integer');
   GetNum := Look;
   GetChar;
end;

function GetBoolean: boolean;
var c: boolean;
begin
   if not IsBoolean(Look) then Expected('Boolean Literal');
   c := UpCase(Look) = 'T';
   GetChar;
   GetBoolean := c;
end;

procedure Emit(s: string); begin Write(^I, s); end;
procedure EmitLn(s: string); begin Emit(s); WriteLn; end;

function NewLabel: string;
var s: string;
begin Str(LCount, s); NewLabel := 'L' + s; Inc(LCount); end;

procedure PostLabel(L: string); begin WriteLn(L, ':'); end;

{--------------------------------------------------------------}
{ Arithmetic expression }
procedure Expression; forward;

procedure Factor;
begin
   if Look = '(' then begin Match('('); Expression; Match(')'); end
   else if IsAlpha(Look) then EmitLn('MOVE ' + GetName + '(PC),D0')
   else EmitLn('MOVE #' + GetNum + ',D0');
end;

procedure Multiply;
begin Match('*'); Factor; EmitLn('MULS (SP)+,D0'); end;

procedure Divide;
begin Match('/'); Factor;
   EmitLn('MOVE (SP)+,D1'); EmitLn('EXS.L D0'); EmitLn('DIVS D1,D0'); end;

procedure Term;
begin
   Factor;
   while IsMulop(Look) do begin
      EmitLn('MOVE D0,-(SP)');
      case Look of '*': Multiply; '/': Divide; end;
   end;
end;

procedure Add;
begin Match('+'); Term; EmitLn('ADD (SP)+,D0'); end;

procedure Subtract;
begin Match('-'); Term; EmitLn('SUB (SP)+,D0'); EmitLn('NEG D0'); end;

procedure Expression;
begin
   if IsAddop(Look) then EmitLn('CLR D0') else Term;
   while IsAddop(Look) do begin
      EmitLn('MOVE D0,-(SP)');
      case Look of '+': Add; '-': Subtract; end;
   end;
end;

{--------------------------------------------------------------}
{ Boolean expression }
procedure BoolExpression; forward;

{ relation: ==, !=, <, > all via CMP + set-D0-to-0-or-(-1) }

procedure Equals;
begin
   Match('=');
   Expression;
   EmitLn('CMP (SP)+,D0');
   EmitLn('SEQ D0');
end;

procedure NotEquals;
begin
   Match('#');
   Expression;
   EmitLn('CMP (SP)+,D0');
   EmitLn('SNE D0');
end;

procedure Less;
begin
   Match('<');
   Expression;
   EmitLn('CMP (SP)+,D0');
   EmitLn('SGE D0');
end;

procedure Greater;
begin
   Match('>');
   Expression;
   EmitLn('CMP (SP)+,D0');
   EmitLn('SLE D0');
end;

procedure Relation;
begin
   Expression;
   if IsRelop(Look) then begin
      EmitLn('MOVE D0,-(SP)');
      case Look of
         '=': Equals;
         '#': NotEquals;
         '<': Less;
         '>': Greater;
      end;
      EmitLn('TST D0');
   end;
end;

procedure BoolFactor;
begin
   if IsBoolean(Look) then begin
      if GetBoolean then EmitLn('MOVE #-1,D0')
      else EmitLn('CLR D0');
   end
   else
      Relation;
end;

procedure NotFactor;
begin
   if Look = '!' then begin Match('!'); BoolFactor; EmitLn('EOR #-1,D0'); end
   else BoolFactor;
end;

procedure BoolTerm;
begin
   NotFactor;
   while Look = '&' do begin
      EmitLn('MOVE D0,-(SP)');
      Match('&');
      NotFactor;
      EmitLn('AND (SP)+,D0');
   end;
end;

procedure BoolOr;
begin Match('|'); BoolTerm; EmitLn('OR (SP)+,D0'); end;

procedure BoolXor;
begin Match('~'); BoolTerm; EmitLn('EOR (SP)+,D0'); end;

procedure BoolExpression;
begin
   BoolTerm;
   while IsOrop(Look) do begin
      EmitLn('MOVE D0,-(SP)');
      case Look of
         '|': BoolOr;
         '~': BoolXor;
      end;
   end;
end;

{--------------------------------------------------------------}
procedure Init;
begin
   LCount := 0;
   GetChar;
end;

begin
   Init;
   BoolExpression;
end.
