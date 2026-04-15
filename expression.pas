{--------------------------------------------------------------}
program Expression;
{ Chapters 2 & 3: Full expression parser
  Grammar:
    <expression>  ::= <term> [<addop> <term>]*
    <term>        ::= <factor> [<mulop> <factor>]*
    <factor>      ::= <number> | (<expression>) | <ident>
    <ident>       ::= <name> | <name>()
  Handles unary plus/minus.
  Emits 68000-style assembly.                                  }
{--------------------------------------------------------------}

const TAB = ^I;

var Look: char;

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

function IsAddop(c: char): boolean;
begin IsAddop := c in ['+','-']; end;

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

procedure Emit(s: string); begin Write(TAB, s); end;

procedure EmitLn(s: string); begin Emit(s); WriteLn; end;

{--------------------------------------------------------------}
{ Forward decl for mutual recursion }
procedure Expression; forward;

{--------------------------------------------------------------}
{ Parse and Translate an Identifier }
procedure Ident;
var Name: char;
begin
   Name := GetName;
   if Look = '(' then begin
      Match('(');
      Match(')');
      EmitLn('BSR ' + Name);
   end
   else
      EmitLn('MOVE ' + Name + '(PC),D0');
end;

{--------------------------------------------------------------}
{ Parse and Translate a Math Factor }
procedure Factor;
begin
   if Look = '(' then begin
      Match('(');
      Expression;
      Match(')');
   end
   else if IsAlpha(Look) then
      Ident
   else
      EmitLn('MOVE #' + GetNum + ',D0');
end;

{--------------------------------------------------------------}
{ Recognize and Translate a Multiply }
procedure Multiply;
begin
   Match('*');
   Factor;
   EmitLn('MULS (SP)+,D0');
end;

{--------------------------------------------------------------}
{ Recognize and Translate a Divide }
procedure Divide;
begin
   Match('/');
   Factor;
   EmitLn('MOVE (SP)+,D1');
   EmitLn('EXS.L D0');
   EmitLn('DIVS D1,D0');
end;

{--------------------------------------------------------------}
{ Parse and Translate a Math Term }
procedure Term;
begin
   Factor;
   while Look in ['*','/'] do begin
      EmitLn('MOVE D0,-(SP)');
      case Look of
         '*': Multiply;
         '/': Divide;
      end;
   end;
end;

{--------------------------------------------------------------}
{ Recognize and Translate an Add }
procedure Add;
begin
   Match('+');
   Term;
   EmitLn('ADD (SP)+,D0');
end;

{--------------------------------------------------------------}
{ Recognize and Translate a Subtract }
procedure Subtract;
begin
   Match('-');
   Term;
   EmitLn('SUB (SP)+,D0');
   EmitLn('NEG D0');
end;

{--------------------------------------------------------------}
{ Parse and Translate an Expression }
procedure Expression;
begin
   if IsAddop(Look) then
      EmitLn('CLR D0')        { handle unary +/- }
   else
      Term;
   while IsAddop(Look) do begin
      EmitLn('MOVE D0,-(SP)');
      case Look of
         '+': Add;
         '-': Subtract;
      end;
   end;
end;

{--------------------------------------------------------------}
{ Parse and Translate an Assignment Statement }
procedure Assignment;
var Name: char;
begin
   Name := GetName;
   Match('=');
   Expression;
   EmitLn('LEA ' + Name + '(PC),A0');
   EmitLn('MOVE D0,(A0)');
end;

procedure Init; begin GetChar; end;

{--------------------------------------------------------------}
begin
   Init;
   Assignment;
   if Look <> ^J then Expected('Newline');
end.
