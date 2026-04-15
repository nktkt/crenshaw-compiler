unit codegen;

{$mode fpc}
{$H+}

interface

uses SysUtils, tinytypes;

var
  Code       : array[0..MaxCode-1] of integer;
  CPos       : integer;
  StringPool : array[0..MaxStrings-1] of string;
  NStrings   : integer;

procedure InitCodegen;
procedure EmitOp(op: TOpcode);
procedure EmitOpArg(op: TOpcode; arg: integer);
procedure EmitJump(op: TOpcode; var slot: integer);
procedure PatchHere(slot: integer);
procedure PatchTo(slot, target: integer);
function  CurrPos: integer;
function  AddString(const s: string): integer;
procedure CGError(const msg: string);

implementation

procedure CGError(const msg: string);
begin
  WriteLn(ErrOutput, 'Codegen error: ', msg);
  Halt(1);
end;

procedure InitCodegen;
begin
  CPos := 0;
  NStrings := 0;
end;

procedure EmitOp(op: TOpcode);
begin
  if LongInt(CPos) >= LongInt(MaxCode) then CGError('code overflow');
  Code[CPos] := Ord(op);
  Inc(CPos);
end;

procedure EmitOpArg(op: TOpcode; arg: integer);
begin
  if LongInt(CPos) + 2 > LongInt(MaxCode) then CGError('code overflow');
  Code[CPos] := Ord(op);
  Code[CPos+1] := arg;
  Inc(CPos, 2);
end;

{ emit a jump-like op with a placeholder arg and return the arg slot index }
procedure EmitJump(op: TOpcode; var slot: integer);
begin
  if LongInt(CPos) + 2 > LongInt(MaxCode) then CGError('code overflow');
  Code[CPos] := Ord(op);
  slot := CPos + 1;
  Code[slot] := 0;
  Inc(CPos, 2);
end;

procedure PatchHere(slot: integer);
begin
  Code[slot] := CPos;
end;

procedure PatchTo(slot, target: integer);
begin
  Code[slot] := target;
end;

function CurrPos: integer;
begin
  CurrPos := CPos;
end;

function AddString(const s: string): integer;
begin
  if NStrings >= MaxStrings then CGError('too many strings');
  StringPool[NStrings] := s;
  AddString := NStrings;
  Inc(NStrings);
end;

end.
