{--------------------------------------------------------------}
program KISS;
{ Chapter 7: Lexical Scanner
  Multi-character identifiers and numbers, keyword table,
  whitespace/newline handling. Demonstrates the scanner by
  reading tokens and printing them.                           }
{--------------------------------------------------------------}

const
   NKW = 11;
   KWlist : array [1..NKW] of string[10] =
     ('IF','ELSE','ENDIF','WHILE','ENDWHILE',
      'READ','WRITE','VAR','BEGIN','END','PROGRAM');
   { KWcode[1] = 'x' (not a keyword); KWcode[i+1] = code for KWlist[i] }
   KWcode : string = 'xilewERWvbNp';

var Look  : char;
    Token : char;         { encoded token type }
    Value : string;       { text of current token }

procedure GetChar; begin Read(Look); end;

procedure Error(s: string);
begin WriteLn; WriteLn(^G, 'Error: ', s, '.'); end;

procedure Abort(s: string); begin Error(s); Halt; end;

procedure Expected(s: string); begin Abort(s + ' Expected'); end;

function IsAlpha(c: char): boolean;
begin IsAlpha := UpCase(c) in ['A'..'Z']; end;

function IsDigit(c: char): boolean;
begin IsDigit := c in ['0'..'9']; end;

function IsAlNum(c: char): boolean;
begin IsAlNum := IsAlpha(c) or IsDigit(c); end;

function IsWhite(c: char): boolean;
begin IsWhite := c in [' ', ^I]; end;

procedure SkipWhite;
begin
   while IsWhite(Look) do GetChar;
end;

procedure NewLine;
begin
   while Look = ^J do begin
      GetChar;
      if Look = ^M then GetChar;
      SkipWhite;
   end;
end;

{--------------------------------------------------------------}
{ Table lookup: linear search KWlist for s, returns index or 0 }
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
{ Get Identifier (multi-char) and classify via keyword table }
procedure GetName;
var k: integer;
begin
   NewLine;
   if not IsAlpha(Look) then Expected('Name');
   Value := '';
   while IsAlNum(Look) do begin
      Value := Value + UpCase(Look);
      GetChar;
   end;
   k := Lookup(Value, NKW);
   Token := KWcode[k + 1];
end;

{--------------------------------------------------------------}
{ Get Number (multi-digit) }
procedure GetNum;
begin
   NewLine;
   if not IsDigit(Look) then Expected('Integer');
   Value := '';
   while IsDigit(Look) do begin
      Value := Value + Look;
      GetChar;
   end;
   Token := '#';
end;

{--------------------------------------------------------------}
{ Get operator character }
procedure GetOp;
begin
   NewLine;
   Token := Look;
   Value := Look;
   GetChar;
end;

{--------------------------------------------------------------}
{ Top-level scanner: read one token }
procedure Next;
begin
   SkipWhite;
   NewLine;
   if IsAlpha(Look) then GetName
   else if IsDigit(Look) then GetNum
   else GetOp;
   SkipWhite;
end;

procedure Init; begin GetChar; end;

{--------------------------------------------------------------}
{ Demo: tokenize input until '.' }
begin
   Init;
   repeat
      Next;
      case Token of
         'x': WriteLn('IDENT  ', Value);
         '#': WriteLn('NUMBER ', Value);
         'i': WriteLn('KEYWORD IF');
         'l': WriteLn('KEYWORD ELSE');
         'e': WriteLn('KEYWORD ENDIF');
         'w': WriteLn('KEYWORD WHILE');
         'E': WriteLn('KEYWORD ENDWHILE');
         'R': WriteLn('KEYWORD READ');
         'W': WriteLn('KEYWORD WRITE');
         'v': WriteLn('KEYWORD VAR');
         'b': WriteLn('KEYWORD BEGIN');
         'N': WriteLn('KEYWORD END');
         'p': WriteLn('KEYWORD PROGRAM');
         else WriteLn('OP     ', Value);
      end;
   until Token = '.';
end.
