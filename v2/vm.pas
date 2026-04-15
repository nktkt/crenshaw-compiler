unit vm;

{$mode fpc}
{$H+}

interface

uses SysUtils, tinytypes, codegen;

procedure Execute;

implementation

var
  VMData  : array[0..MaxData-1] of integer;
  VMStack : array[0..MaxStack-1] of integer;
  SP      : integer;
  FP      : integer;
  PC      : integer;

procedure VMError(const msg: string);
begin
  WriteLn(ErrOutput, 'VM error at PC=', PC, ': ', msg);
  Halt(1);
end;

procedure Push(v: integer);
begin
  if SP >= MaxStack then VMError('stack overflow');
  VMStack[SP] := v;
  Inc(SP);
end;

function Pop: integer;
begin
  if SP <= 0 then VMError('stack underflow');
  Dec(SP);
  Pop := VMStack[SP];
end;

function FetchArg: integer;
begin
  FetchArg := Code[PC];
  Inc(PC);
end;

procedure Execute;
var
  op       : TOpcode;
  a, b, v  : integer;
  nlocals  : integer;
  i        : integer;
  retAddr  : integer;
  savedFP  : integer;
  nparams  : integer;
  sidx     : integer;
  chCh     : char;
begin
  PC := 0;
  SP := 0;
  FP := 0;
  for i := 0 to MaxData - 1 do VMData[i] := 0;
  while True do
  begin
    if (PC < 0) or (LongInt(PC) >= LongInt(MaxCode)) then VMError('PC out of range');
    op := TOpcode(Code[PC]);
    Inc(PC);
    case op of
      opHALT: exit;
      opPUSH:
        begin
          v := FetchArg;
          Push(v);
        end;
      opLOADG:
        begin
          v := FetchArg;
          Push(VMData[v]);
        end;
      opSTOREG:
        begin
          v := FetchArg;
          VMData[v] := Pop;
        end;
      opLOADL:
        begin
          v := FetchArg;
          Push(VMStack[FP + v]);
        end;
      opSTOREL:
        begin
          v := FetchArg;
          VMStack[FP + v] := Pop;
        end;
      opADD: begin b := Pop; a := Pop; Push(a + b); end;
      opSUB: begin b := Pop; a := Pop; Push(a - b); end;
      opMUL: begin b := Pop; a := Pop; Push(a * b); end;
      opDIV:
        begin
          b := Pop; a := Pop;
          if b = 0 then VMError('division by zero');
          Push(a div b);
        end;
      opMOD:
        begin
          b := Pop; a := Pop;
          if b = 0 then VMError('mod by zero');
          Push(a mod b);
        end;
      opNEG: begin a := Pop; Push(-a); end;
      opAND:
        begin
          b := Pop; a := Pop;
          if (a <> 0) and (b <> 0) then Push(1) else Push(0);
        end;
      opOR:
        begin
          b := Pop; a := Pop;
          if (a <> 0) or (b <> 0) then Push(1) else Push(0);
        end;
      opXOR:
        begin
          b := Pop; a := Pop;
          if (a <> 0) xor (b <> 0) then Push(1) else Push(0);
        end;
      opNOT:
        begin
          a := Pop;
          if a = 0 then Push(1) else Push(0);
        end;
      opCEQ: begin b := Pop; a := Pop; if a = b then Push(1) else Push(0); end;
      opCNE: begin b := Pop; a := Pop; if a <> b then Push(1) else Push(0); end;
      opCLT: begin b := Pop; a := Pop; if a < b then Push(1) else Push(0); end;
      opCGT: begin b := Pop; a := Pop; if a > b then Push(1) else Push(0); end;
      opCLE: begin b := Pop; a := Pop; if a <= b then Push(1) else Push(0); end;
      opCGE: begin b := Pop; a := Pop; if a >= b then Push(1) else Push(0); end;
      opJMP:
        begin
          v := FetchArg;
          PC := v;
        end;
      opJZ:
        begin
          v := FetchArg;
          a := Pop;
          if a = 0 then PC := v;
        end;
      opJNZ:
        begin
          v := FetchArg;
          a := Pop;
          if a <> 0 then PC := v;
        end;
      opCALL, opCALLF:
        begin
          v := FetchArg;
          Push(PC);     { retAddr }
          PC := v;
        end;
      opENTER:
        begin
          nlocals := FetchArg;
          Push(FP);     { savedFP }
          FP := SP;
          for i := 1 to nlocals do Push(0);
        end;
      opLEAVE:
        begin
          SP := FP;
          savedFP := Pop;
          FP := savedFP;
        end;
      opRET:
        begin
          nparams := FetchArg;
          retAddr := Pop;
          SP := SP - nparams;
          if SP < 0 then VMError('stack underflow on RET');
          PC := retAddr;
        end;
      opRETV:
        begin
          { Callee pushed the return value on top of a fully-populated frame.
            Atomically: pop value, discard locals (SP := FP), pop savedFP,
            pop retAddr, discard nparams args, write value into the
            placeholder slot at SP-1. }
          nparams := FetchArg;
          v := Pop;                 { return value }
          SP := FP;                 { discard locals }
          savedFP := Pop;
          FP := savedFP;
          retAddr := Pop;
          SP := SP - nparams;
          if SP <= 0 then VMError('stack underflow on RETV');
          VMStack[SP - 1] := v;     { overwrite placeholder }
          PC := retAddr;
        end;
      opSTOREGB:
        begin
          v := FetchArg;
          a := Pop;
          { sign-extend from 8 bits }
          a := SmallInt(ShortInt(a));
          VMData[v] := a;
        end;
      opSTOREGW:
        begin
          v := FetchArg;
          a := Pop;
          a := SmallInt(a);
          VMData[v] := a;
        end;
      opSTOREGC:
        begin
          v := FetchArg;
          a := Pop and $FF;
          VMData[v] := a;
        end;
      opSTORELB:
        begin
          v := FetchArg;
          a := Pop;
          a := SmallInt(ShortInt(a));
          VMStack[FP + v] := a;
        end;
      opSTORELW:
        begin
          v := FetchArg;
          a := Pop;
          a := SmallInt(a);
          VMStack[FP + v] := a;
        end;
      opSTORELC:
        begin
          v := FetchArg;
          a := Pop and $FF;
          VMStack[FP + v] := a;
        end;
      opLOADGB:
        begin
          v := FetchArg;
          Push(SmallInt(ShortInt(VMData[v])));
        end;
      opLOADGW:
        begin
          v := FetchArg;
          Push(SmallInt(VMData[v]));
        end;
      opLOADGC:
        begin
          v := FetchArg;
          Push(VMData[v] and $FF);
        end;
      opLOADLB:
        begin
          v := FetchArg;
          Push(SmallInt(ShortInt(VMStack[FP + v])));
        end;
      opLOADLW:
        begin
          v := FetchArg;
          Push(SmallInt(VMStack[FP + v]));
        end;
      opLOADLC:
        begin
          v := FetchArg;
          Push(VMStack[FP + v] and $FF);
        end;
      opREAD:
        begin
          Read(v);
          Push(v);
        end;
      opWRITE:
        begin
          a := Pop;
          Write(a);
        end;
      opWRITEI:
        begin
          a := Pop;
          Write(a);
        end;
      opWRITELN:
        begin
          WriteLn;
        end;
      opPRINTS:
        begin
          sidx := FetchArg;
          Write(StringPool[sidx]);
        end;
      opWRITECH:
        begin
          a := Pop;
          Write(Chr(a and $FF));
        end;
      opREADCH:
        begin
          { read one character from stdin; treat EOL as newline }
          if EOF then
            Push(0)
          else
          begin
            if EOLn then
            begin
              ReadLn;
              Push(Ord(#10));
            end
            else
            begin
              Read(chCh);
              Push(Ord(chCh));
            end;
          end;
        end;
    else
      VMError('unknown opcode ' + IntToStr(Ord(op)));
    end;
  end;
end;

end.
