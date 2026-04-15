{--------------------------------------------------------------}
program Control;
{ Chapter 5: Control Constructs (single-char tokens)
  Keywords: i=IF, l=ELSE, e=ENDIF, w=WHILE, e=ENDWHILE (reused),
            p=LOOP, e=ENDLOOP, r=REPEAT, u=UNTIL, f=FOR, e=ENDFOR,
            d=DO, b=BREAK. Crenshaw uses single-char abbrevs here.
  Conditions are stubbed as "<condition>" placeholder (Ch5 does
  not yet parse booleans — that comes in Ch6).                 }
{--------------------------------------------------------------}

var Look : char;
    LCount: integer;        { label counter }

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

procedure Emit(s: string); begin Write(^I, s); end;
procedure EmitLn(s: string); begin Emit(s); WriteLn; end;

{--------------------------------------------------------------}
{ Generate a Unique Label }
function NewLabel: string;
var s: string;
begin
   Str(LCount, s);
   NewLabel := 'L' + s;
   Inc(LCount);
end;

procedure PostLabel(L: string);
begin WriteLn(L, ':'); end;

{--------------------------------------------------------------}
{ --- Expression (reused from Ch2-3) --- }
procedure Expression; forward;

procedure Factor;
begin
   if Look = '(' then begin Match('('); Expression; Match(')'); end
   else if IsAlpha(Look) then begin
      EmitLn('MOVE ' + GetName + '(PC),D0');
   end
   else
      EmitLn('MOVE #' + GetNum + ',D0');
end;

procedure Multiply;
begin Match('*'); Factor; EmitLn('MULS (SP)+,D0'); end;

procedure Divide;
begin Match('/'); Factor;
   EmitLn('MOVE (SP)+,D1'); EmitLn('EXS.L D0'); EmitLn('DIVS D1,D0'); end;

procedure Term;
begin
   Factor;
   while Look in ['*','/'] do begin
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
{ Parse and Translate a Boolean Condition (placeholder, Ch5) }
procedure Condition;
begin
   EmitLn('<condition>');       { stub — real impl in Ch6 }
end;

{--------------------------------------------------------------}
{ Forward for recursive constructs }
procedure Block(L: string); forward;

{ IF <condition> <block> [ELSE <block>] ENDIF }
procedure DoIf(L: string);
var L1, L2: string;
begin
   Match('i');
   Condition;
   L1 := NewLabel; L2 := L1;
   EmitLn('BEQ ' + L1);
   Block(L);
   if Look = 'l' then begin
      Match('l');
      L2 := NewLabel;
      EmitLn('BRA ' + L2);
      PostLabel(L1);
      Block(L);
   end;
   Match('e');
   PostLabel(L2);
end;

{ WHILE <condition> <block> ENDWHILE }
procedure DoWhile;
var L1, L2: string;
begin
   Match('w');
   L1 := NewLabel; L2 := NewLabel;
   PostLabel(L1);
   Condition;
   EmitLn('BEQ ' + L2);
   Block(L2);
   Match('e');
   EmitLn('BRA ' + L1);
   PostLabel(L2);
end;

{ LOOP <block> ENDLOOP }
procedure DoLoop;
var L1, L2: string;
begin
   Match('p');
   L1 := NewLabel; L2 := NewLabel;
   PostLabel(L1);
   Block(L2);
   Match('e');
   EmitLn('BRA ' + L1);
   PostLabel(L2);
end;

{ REPEAT <block> UNTIL <condition> }
procedure DoRepeat;
var L1, L2: string;
begin
   Match('r');
   L1 := NewLabel; L2 := NewLabel;
   PostLabel(L1);
   Block(L2);
   Match('u');
   Condition;
   EmitLn('BEQ ' + L1);
   PostLabel(L2);
end;

{ FOR <ident>=<expr1> <expr2> <block> ENDFOR }
procedure DoFor;
var L1, L2: string;
    Name: char;
begin
   Match('f');
   L1 := NewLabel; L2 := NewLabel;
   Name := GetName;
   Match('=');
   Expression;
   EmitLn('SUBQ #1,D0');
   EmitLn('LEA ' + Name + '(PC),A0');
   EmitLn('MOVE D0,(A0)');
   Expression;
   EmitLn('MOVE D0,-(SP)');
   PostLabel(L1);
   EmitLn('LEA ' + Name + '(PC),A0');
   EmitLn('MOVE (A0),D0');
   EmitLn('ADDQ #1,D0');
   EmitLn('MOVE D0,(A0)');
   EmitLn('CMP (SP),D0');
   EmitLn('BGT ' + L2);
   Block(L2);
   Match('e');
   EmitLn('BRA ' + L1);
   PostLabel(L2);
   EmitLn('ADDQ #2,SP');
end;

{ DO <expr> <block> ENDDO — count-down loop }
procedure DoDo;
var L1, L2: string;
begin
   Match('d');
   L1 := NewLabel; L2 := NewLabel;
   Expression;
   EmitLn('SUBQ #1,D0');
   PostLabel(L1);
   EmitLn('MOVE D0,-(SP)');
   Block(L2);
   EmitLn('MOVE (SP)+,D0');
   EmitLn('DBRA D0,' + L1);
   EmitLn('SUBQ #2,SP');
   PostLabel(L2);
   EmitLn('ADDQ #2,SP');
end;

{ BREAK }
procedure DoBreak(L: string);
begin
   Match('b');
   if L <> '' then EmitLn('BRA ' + L)
   else Abort('No loop to break from');
end;

{ Assignment }
procedure Assignment;
var Name: char;
begin
   Name := GetName;
   Match('=');
   Expression;
   EmitLn('LEA ' + Name + '(PC),A0');
   EmitLn('MOVE D0,(A0)');
end;

{ Recognize and Translate a Statement Block }
procedure Block(L: string);
begin
   while not (Look in ['e','l','u']) do begin
      case Look of
         'i': DoIf(L);
         'w': DoWhile;
         'p': DoLoop;
         'r': DoRepeat;
         'f': DoFor;
         'd': DoDo;
         'b': DoBreak(L);
         else Assignment;
      end;
   end;
end;

procedure DoProgram;
begin
   Block('');
   if Look <> 'e' then Expected('End');
   EmitLn('END');
end;

procedure Init;
begin
   LCount := 0;
   GetChar;
end;

{--------------------------------------------------------------}
begin
   Init;
   DoProgram;
end.
