unit symtab;

{$mode fpc}
{$H+}

interface

uses SysUtils, tinytypes;

var
  Sym      : array[0..MaxSym-1] of TSymbol;
  NSym     : integer;
  DataSlot : integer;
  ScopeBase: integer;  { first local-scope sym index; 0 if at global }

procedure InitSymtab;
function  FindSym(const name: string): integer;  { -1 if not found }
function  AddVar(const name: string): integer;   { returns sym index }
function  AddProc(const name: string; addr: integer): integer;
function  AddFunc(const name: string; addr: integer; retType: TTypeTag): integer;
function  AddParam(const name: string; offset: integer): integer;
function  AddLocal(const name: string; offset: integer): integer;
procedure EnterScope;
procedure LeaveScope;
procedure SymError(const msg: string);

implementation

procedure SymError(const msg: string);
begin
  WriteLn(ErrOutput, 'Symtab error: ', msg);
  Halt(1);
end;

procedure InitSymtab;
begin
  NSym := 0;
  DataSlot := 0;
  ScopeBase := 0;
end;

function FindSym(const name: string): integer;
var i: integer;
begin
  for i := NSym - 1 downto 0 do
    if Sym[i].Name = name then
      exit(i);
  FindSym := -1;
end;

function AddSym(const name: string): integer;
begin
  if NSym >= MaxSym then SymError('too many symbols');
  Sym[NSym].Name := name;
  Sym[NSym].Kind := skNone;
  Sym[NSym].Typ := ttLong;
  Sym[NSym].Slot := 0;
  Sym[NSym].Addr := 0;
  Sym[NSym].NParams := 0;
  AddSym := NSym;
  Inc(NSym);
end;

function AddVar(const name: string): integer;
var i: integer;
begin
  if FindSym(name) >= 0 then SymError('duplicate name ' + name);
  i := AddSym(name);
  Sym[i].Kind := skGlobal;
  Sym[i].Slot := DataSlot;
  Inc(DataSlot);
  AddVar := i;
end;

function AddProc(const name: string; addr: integer): integer;
var i: integer;
begin
  if FindSym(name) >= 0 then SymError('duplicate name ' + name);
  i := AddSym(name);
  Sym[i].Kind := skProc;
  Sym[i].Addr := addr;
  AddProc := i;
end;

function AddFunc(const name: string; addr: integer; retType: TTypeTag): integer;
var i: integer;
begin
  if FindSym(name) >= 0 then SymError('duplicate name ' + name);
  i := AddSym(name);
  Sym[i].Kind := skFunc;
  Sym[i].Addr := addr;
  Sym[i].Typ := retType;
  AddFunc := i;
end;

function AddParam(const name: string; offset: integer): integer;
var i: integer;
begin
  { no dup check against locals of same scope only }
  i := AddSym(name);
  Sym[i].Kind := skParam;
  Sym[i].Slot := offset;
  AddParam := i;
end;

function AddLocal(const name: string; offset: integer): integer;
var i: integer;
begin
  i := AddSym(name);
  Sym[i].Kind := skLocal;
  Sym[i].Slot := offset;
  AddLocal := i;
end;

procedure EnterScope;
begin
  ScopeBase := NSym;
end;

procedure LeaveScope;
begin
  NSym := ScopeBase;
  ScopeBase := 0;
end;

end.
