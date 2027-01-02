unit uProgressiveLineScan;

interface

uses
  SysUtils, uTextEncoding;

type
  TProgressiveCheckpointProc = reference to procedure(
    const ALine0, AOffset0: Int64);

  { CR, LF and CRLF terminate a line; a trailing terminator creates no extra
    line. Checkpoints refer to zero-based byte offsets. CompletedLines excludes
    an incomplete line and a CR awaiting its possible LF until Finish. A caller
    publishing checkpoints must flush its writer before publishing the count. }
  TProgressiveLineScanner = class
  private
    FKind: TEncodedLineScanKind;
    FUnitBytes: Integer;
    FInterval: Integer;
    FOnCheckpoint: TProgressiveCheckpointProc;
    FOffset: Int64;
    FLineStart: Int64;
    FCompleted: Int64;
    FHasLine: Boolean;
    FPendingCR: Boolean;
    FPendingCREnd: Int64;
    FUnit: array[0..3] of Byte;
    FUnitCount: Integer;
    FFinished: Boolean;
    procedure StartLine;
    procedure EndLine(const AEnd: Int64);
    procedure Content;
    procedure ProcessUnit(const AValue: Cardinal; const AEnd: Int64);
    procedure FeedBytes(AData: PByte; ALen: NativeInt);
  public
    constructor Create(AKind: TEncodedLineScanKind; ACheckpointInterval: Integer;
      const AOnCheckpoint: TProgressiveCheckpointProc);
    procedure Feed(AData: PByte; ALen: NativeInt);
    procedure Finish;
    property CompletedLines: Int64 read FCompleted;
    property CompletedBytes: Int64 read FLineStart;
    property BytesRead: Int64 read FOffset;
  end;

implementation

{$Q-}
{$R-}

constructor TProgressiveLineScanner.Create(AKind: TEncodedLineScanKind;
  ACheckpointInterval: Integer; const AOnCheckpoint: TProgressiveCheckpointProc);
begin
  inherited Create;
  if ACheckpointInterval <= 0 then
    raise EArgumentOutOfRangeException.Create('Checkpoint interval must be positive');
  FKind := AKind;
  FUnitBytes := EncodedLineUnitBytes(AKind);
  FInterval := ACheckpointInterval;
  FOnCheckpoint := AOnCheckpoint;
end;

procedure TProgressiveLineScanner.StartLine;
begin
  if FHasLine then Exit;
  FHasLine := True;
  if Assigned(FOnCheckpoint) and ((FCompleted mod FInterval) = 0) then
    FOnCheckpoint(FCompleted, FLineStart);
end;

procedure TProgressiveLineScanner.EndLine(const AEnd: Int64);
begin
  Inc(FCompleted);
  FHasLine := False;
  FLineStart := AEnd;
end;

procedure TProgressiveLineScanner.Content;
begin
  if FPendingCR then
  begin
    FPendingCR := False;
    EndLine(FPendingCREnd);
  end;
  StartLine;
end;

procedure TProgressiveLineScanner.ProcessUnit(const AValue: Cardinal;
  const AEnd: Int64);
begin
  if FPendingCR then
  begin
    FPendingCR := False;
    if AValue = 10 then
    begin
      EndLine(AEnd);
      Exit;
    end;
    EndLine(FPendingCREnd);
  end;
  StartLine;
  case AValue of
    13:
      begin
        FPendingCR := True;
        FPendingCREnd := AEnd;
      end;
    10: EndLine(AEnd);
  end;
end;

procedure TProgressiveLineScanner.FeedBytes(AData: PByte; ALen: NativeInt);
const
  LO: UInt64 = $0101010101010101;
  HI: UInt64 = $8080808080808080;
  CR: UInt64 = $0D0D0D0D0D0D0D0D;
  LF: UInt64 = $0A0A0A0A0A0A0A0A;
var
  I, J, ContentStart: NativeInt;
  W, X, Y: UInt64;
begin
  I := 0;
  ContentStart := 0;
  while I + SizeOf(UInt64) <= ALen do
  begin
    W := PUInt64(@AData[I])^;
    X := W xor CR;
    Y := W xor LF;
    if (((X - LO) and not X and HI) = 0) and
       (((Y - LO) and not Y and HI) = 0) then
      Inc(I, SizeOf(UInt64))
    else
    begin
      for J := 0 to SizeOf(UInt64) - 1 do
      begin
        if (AData[I] = 10) or (AData[I] = 13) then
        begin
          if I > ContentStart then Content;
          ProcessUnit(AData[I], FOffset + I + 1);
          ContentStart := I + 1;
        end;
        Inc(I);
      end;
    end;
  end;
  while I < ALen do
  begin
    if (AData[I] = 10) or (AData[I] = 13) then
    begin
      if I > ContentStart then Content;
      ProcessUnit(AData[I], FOffset + I + 1);
      ContentStart := I + 1;
    end;
    Inc(I);
  end;
  if I > ContentStart then Content;
end;

{ Posicao do primeiro byte 10 ou 13; ALen se nao ha'. }
function FindBreakByte(P: PByte; ALen: NativeInt): NativeInt;
const
  LO: UInt64 = $0101010101010101;
  HI: UInt64 = $8080808080808080;
  CR: UInt64 = $0D0D0D0D0D0D0D0D;
  LF: UInt64 = $0A0A0A0A0A0A0A0A;
var
  X, Y: UInt64;
begin
  Result := 0;
  while Result + SizeOf(UInt64) <= ALen do
  begin
    X := PUInt64(P + Result)^ xor CR;
    Y := PUInt64(P + Result)^ xor LF;
    if (((X - LO) and not X) or ((Y - LO) and not Y)) and HI <> 0 then Break;
    Inc(Result, SizeOf(UInt64));
  end;
  while (Result < ALen) and (P[Result] <> 10) and (P[Result] <> 13) do Inc(Result);
end;

procedure TProgressiveLineScanner.Feed(AData: PByte; ALen: NativeInt);
var
  I, J: NativeInt;
  Value: Cardinal;
begin
  if FFinished then
    raise EInvalidOpException.Create('Line scanner has already finished');
  if (ALen < 0) or ((ALen > 0) and (AData = nil)) then
    raise EArgumentException.Create('Invalid line scan buffer');
  if ALen = 0 then Exit;
  if FOffset > High(Int64) - ALen then
    raise EArgumentOutOfRangeException.Create('Line scan offset overflow');
  if FKind = elskByte then
    FeedBytes(AData, ALen)
  else
  begin
    I := 0;
    while I < ALen do
    begin
      { Ate' o proximo byte 10 ou 13 nao ha' quebra: os caracteres inteiros antes dele passam de
        uma vez. }
      if FUnitCount = 0 then
      begin
        J := FindBreakByte(AData + I, ALen - I) and not NativeInt(FUnitBytes - 1);
        if J > 0 then
        begin
          Content;
          Inc(I, J);
          Continue;
        end;
      end;
      FUnit[FUnitCount] := AData[I];
      Inc(FUnitCount);
      if FUnitCount = FUnitBytes then
      begin
        Value := 0;
        if FKind in [elskUtf16BE, elskUtf32BE] then
          for J := 0 to FUnitBytes - 1 do
            Value := (Value shl 8) or FUnit[J]
        else
          for J := FUnitBytes - 1 downto 0 do
            Value := (Value shl 8) or FUnit[J];
        FUnitCount := 0;
        ProcessUnit(Value, FOffset + I + 1);
      end;
      Inc(I);
    end;
  end;
  Inc(FOffset, ALen);
end;

procedure TProgressiveLineScanner.Finish;
begin
  if FFinished then
    raise EInvalidOpException.Create('Line scanner has already finished');
  if FPendingCR then
  begin
    FPendingCR := False;
    EndLine(FPendingCREnd);
  end;
  if FUnitCount > 0 then
    StartLine;
  if FHasLine then
  begin
    Inc(FCompleted);
    FLineStart := FOffset;
  end;
  FFinished := True;
end;

end.
