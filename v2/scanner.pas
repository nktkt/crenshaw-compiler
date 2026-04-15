unit scanner;

{$mode fpc}
{$H+}

interface

uses SysUtils, tinytypes;

var
  Token  : TTokKind;
  TokStr : string;
  TokNum : integer;
  Line   : integer;

procedure InitScanner(const fname: string);
procedure NextTok;
procedure ExpectTok(t: TTokKind);
function  AcceptTok(t: TTokKind): boolean;
procedure ScanError(const msg: string);

implementation

var
  Src      : Text;
  Look     : char;
  AtEOF    : boolean;

procedure ScanError(const msg: string);
begin
  WriteLn(ErrOutput, 'Scan error [line ', Line, ']: ', msg);
  Halt(1);
end;

procedure GetChar;
begin
  if AtEOF then
  begin
    Look := #0;
    exit;
  end;
  if EOF(Src) then
  begin
    AtEOF := True;
    Look := #0;
    exit;
  end;
  Read(Src, Look);
  if Look = #10 then
    Inc(Line);
end;

procedure SkipWhiteAndComments;
begin
  while True do
  begin
    while (not AtEOF) and (Look in [' ', #9, #10, #13]) do
      GetChar;
    if (not AtEOF) and (Look = '{') then
    begin
      while (not AtEOF) and (Look <> '}') do
        GetChar;
      if not AtEOF then GetChar; { consume }
    end
    else
      exit;
  end;
end;

function IsAlpha(c: char): boolean;
begin
  IsAlpha := ((c >= 'A') and (c <= 'Z')) or ((c >= 'a') and (c <= 'z')) or (c = '_');
end;

function IsDigit(c: char): boolean;
begin
  IsDigit := (c >= '0') and (c <= '9');
end;

function IsAlNum(c: char): boolean;
begin
  IsAlNum := IsAlpha(c) or IsDigit(c);
end;

function UpCaseStr(const s: string): string;
var i: integer; r: string;
begin
  r := s;
  for i := 1 to Length(r) do
    if (r[i] >= 'a') and (r[i] <= 'z') then
      r[i] := Chr(Ord(r[i]) - 32);
  UpCaseStr := r;
end;

function LookupKeyword(const s: string): TTokKind;
var u: string;
begin
  u := UpCaseStr(s);
  if u = 'PROGRAM'   then exit(tkProgram);
  if u = 'BEGIN'     then exit(tkBegin);
  if u = 'END'       then exit(tkEnd);
  if u = 'VAR'       then exit(tkVar);
  if u = 'PROCEDURE' then exit(tkProcedure);
  if u = 'FUNCTION'  then exit(tkFunction);
  if u = 'IF'        then exit(tkIf);
  if u = 'ELSE'      then exit(tkElse);
  if u = 'ENDIF'     then exit(tkEndIf);
  if u = 'THEN'      then exit(tkThen);
  if u = 'WHILE'     then exit(tkWhile);
  if u = 'ENDWHILE'  then exit(tkEndWhile);
  if u = 'DO'        then exit(tkDo);
  if u = 'READ'      then exit(tkRead);
  if u = 'WRITE'     then exit(tkWrite);
  if u = 'WRITELN'   then exit(tkWriteLn);
  if u = 'HALT'      then exit(tkHalt);
  if u = 'RETURN'    then exit(tkReturn);
  if u = 'AND'       then exit(tkAnd);
  if u = 'OR'        then exit(tkOr);
  if u = 'XOR'       then exit(tkXor);
  if u = 'NOT'       then exit(tkNot);
  if u = 'INT'       then exit(tkIntType);
  if u = 'LONG'      then exit(tkLongType);
  if u = 'WORD'      then exit(tkWordType);
  if u = 'BYTE'      then exit(tkByteType);
  if u = 'CHAR'      then exit(tkCharType);
  if u = 'WRITECH'   then exit(tkWriteCh);
  if u = 'READCH'    then exit(tkReadCh);
  LookupKeyword := tkIdent;
end;

procedure ReadIdent;
var s: string;
begin
  s := '';
  while (not AtEOF) and IsAlNum(Look) do
  begin
    s := s + Look;
    GetChar;
  end;
  TokStr := s;
  Token := LookupKeyword(s);
  if Token = tkIdent then
    TokStr := UpCaseStr(s);
end;

procedure ReadNumber;
var n: integer;
begin
  n := 0;
  TokStr := '';
  while (not AtEOF) and IsDigit(Look) do
  begin
    n := n * 10 + (Ord(Look) - Ord('0'));
    TokStr := TokStr + Look;
    GetChar;
  end;
  TokNum := n;
  Token := tkNumber;
end;

procedure ReadString;
var s: string;
begin
  s := '';
  GetChar; { skip opening quote }
  while (not AtEOF) and (Look <> '''') do
  begin
    s := s + Look;
    GetChar;
  end;
  if not AtEOF then GetChar; { skip closing quote }
  TokStr := s;
  if Length(s) = 1 then
  begin
    TokNum := Ord(s[1]);
    Token := tkCharLit;
  end
  else
    Token := tkString;
end;

procedure ReadStringDQ;
var s: string;
begin
  s := '';
  GetChar;
  while (not AtEOF) and (Look <> '"') do
  begin
    s := s + Look;
    GetChar;
  end;
  if not AtEOF then GetChar;
  TokStr := s;
  Token := tkString;
end;

procedure NextTok;
begin
  SkipWhiteAndComments;
  if AtEOF then
  begin
    Token := tkEOF;
    TokStr := '<eof>';
    exit;
  end;
  if IsAlpha(Look) then
  begin
    ReadIdent;
    exit;
  end;
  if IsDigit(Look) then
  begin
    ReadNumber;
    exit;
  end;
  case Look of
    '+': begin Token := tkPlus;  TokStr := '+'; GetChar; end;
    '-': begin Token := tkMinus; TokStr := '-'; GetChar; end;
    '*': begin Token := tkStar;  TokStr := '*'; GetChar; end;
    '/': begin Token := tkSlash; TokStr := '/'; GetChar; end;
    '%': begin Token := tkPercent; TokStr := '%'; GetChar; end;
    '(': begin Token := tkLParen; TokStr := '('; GetChar; end;
    ')': begin Token := tkRParen; TokStr := ')'; GetChar; end;
    ',': begin Token := tkComma; TokStr := ','; GetChar; end;
    ';': begin Token := tkSemicolon; TokStr := ';'; GetChar; end;
    '.': begin Token := tkDot; TokStr := '.'; GetChar; end;
    '=': begin Token := tkEQ; TokStr := '='; GetChar; end;
    ':':
      begin
        GetChar;
        if (not AtEOF) and (Look = '=') then
        begin
          Token := tkAssign; TokStr := ':='; GetChar;
        end
        else
        begin
          Token := tkColon; TokStr := ':';
        end;
      end;
    '<':
      begin
        GetChar;
        if (not AtEOF) and (Look = '=') then
        begin
          Token := tkLE; TokStr := '<='; GetChar;
        end
        else if (not AtEOF) and (Look = '>') then
        begin
          Token := tkNE; TokStr := '<>'; GetChar;
        end
        else
        begin
          Token := tkLT; TokStr := '<';
        end;
      end;
    '>':
      begin
        GetChar;
        if (not AtEOF) and (Look = '=') then
        begin
          Token := tkGE; TokStr := '>='; GetChar;
        end
        else
        begin
          Token := tkGT; TokStr := '>';
        end;
      end;
    '!':
      begin
        GetChar;
        if (not AtEOF) and (Look = '=') then
        begin
          Token := tkNE; TokStr := '!='; GetChar;
        end
        else
        begin
          Token := tkBang; TokStr := '!';
        end;
      end;
    '''': ReadString;
    '"' : ReadStringDQ;
  else
    ScanError('unexpected character: ' + Look);
  end;
end;

procedure ExpectTok(t: TTokKind);
begin
  if Token <> t then
    ScanError('expected token kind ' + IntToStr(Ord(t)) + ' got ' + IntToStr(Ord(Token)) + ' (' + TokStr + ')');
  NextTok;
end;

function AcceptTok(t: TTokKind): boolean;
begin
  if Token = t then
  begin
    NextTok;
    AcceptTok := True;
  end
  else
    AcceptTok := False;
end;

procedure InitScanner(const fname: string);
begin
  Assign(Src, fname);
  {$I-}
  Reset(Src);
  {$I+}
  if IOResult <> 0 then
  begin
    WriteLn(ErrOutput, 'cannot open source file: ', fname);
    Halt(1);
  end;
  AtEOF := False;
  Line := 1;
  Token := tkNone;
  TokStr := '';
  TokNum := 0;
  GetChar;
  NextTok;
end;

end.
