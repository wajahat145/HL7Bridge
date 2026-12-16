{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Message;

{ Port of Message.cs: a whole HL7 v2 message. It checks the text, cuts it into
  segments, reads and writes values by path ("PID.5.1"), and writes the
  message back out.

  Paths: SEGMENT.FIELD[.COMPONENT[.SUBCOMPONENT]], all 1-based, for example
  PID.5 (patient name), PID.5.2 (given name), MSH.10 (control id).
  A repetition is written PID.3(2) or PID.3[2]. A segment that occurs more
  than once is written OBX(2).5. MSH.1 is the field separator, MSH.2 the
  delimiters, MSH.3 the sending application.

  The message owns its delimiters (Encoding) and every segment. Segments you
  get back from Segments, SegmentsNamed and DefaultSegment belong to the
  message: do not free them.

  Differences from upstream, on purpose:
  - Encoding is created by the message and cannot be replaced.
  - ParseMessage starts from an empty segment list. Upstream adds to the old
    list, so parsing twice doubles every segment.
  - GetValue returns the element's Value, decoded once. Upstream decodes the
    already-decoded text a second time, so "a\E\F\E\b" would come out as
    "a|b" instead of the literal text "a\F\b".
  - A path with more than 4 parts is invalid. Upstream accepts it and then
    returns something unrelated (the whole segment, or sets nothing).
  - SetValue with a segment occurrence (OBX(2).3) sets only that segment.
    Upstream cannot read the occurrence there and says the segment is missing.
    Without an occurrence it sets every segment of that name, as upstream.
  - SetValue stores the text as you give it, like upstream: it is raw HL7
    text, so "Doe^Jane" makes two components. Escape a literal "|" yourself.
  - Segments and SegmentsNamed give an array of references in the order the
    segments were added. Upstream sorts by sequence number, which is the same
    order unless segments were removed and added again.
  - Not ported: GetACK / GetNACK, AddSegmentMSH, GetMLLP, the async writers.
  - IsSameAs cuts both texts at CR and LF, not at the message's own delimiter.
  - Error text says "occurred" where upstream has the typo "occured". }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.MessageHelper,
  HL7Bridge.Core.Field,
  HL7Bridge.Core.Segment;

type
  THL7Message = class
  private
    FEncoding: THL7Encoding; // owned
    FSegmentsByName: TObjectDictionary<string, TObjectList<THL7Segment>>; // owns the lists, the lists own the segments
    FOrdered: TList<THL7Segment>; // every segment in the order added; does not own
    FAllSegments: TArray<string>;
    FHL7Message: string;
    FVersion: string;
    FMessageStructure: string;
    FMessageControlID: string;
    FProcessingID: string;
    FSegmentCount: Integer;

    procedure ClearSegments;
    procedure Validate;
    procedure NormalizeSegments;
    procedure DecomposeMultibyteHexSequences;
    function NormalizeHex(var ASegments: TArray<string>; ADecomposeLineBreaks: Boolean): Boolean;
    function DecomposeHex(const AHex: string): string;
    function SplitSegmentsKeepingBlanks(const AText: string): TArray<string>;
    class function NthPiece(const AText: string; ADelimiter: Char; AIndex: Integer): string; static;
    class function IsLineBreakByte(const AHex: string): Boolean; static;
    class function ContainsLineBreak(const AHex: string): Boolean; static;
    class procedure Fail(const AKind, AQuery, AReason: string); static;
    function ParseQuery(const AQuery: string; out AParts: TArray<string>): Boolean;
    function FindSegment(const APart, AQuery: string): THL7Segment;
    function FindField(ASegment: THL7Segment; const AFieldRef: string;
      out AReason: string): THL7Field;
    function GetFieldOrFail(const AParts: TArray<string>; const AQuery: string): THL7Field;
  public
    constructor Create; overload;
    { AMessage is the HL7 text. Call ParseMessage to read it. }
    constructor Create(const AMessage: string); overload;
    destructor Destroy; override;

    { Checks and parses HL7Message. Raises EHL7Exception when the text is not a
      valid message. ABypassValidation skips the checks (do not use it to read
      messages from outside). AVerifyRoundTrip writes the parsed message again
      and returns whether it equals the original text. Returns True when parsed
      (and, if asked, when it round-trips). }
    function ParseMessage(ABypassValidation: Boolean = False;
      AVerifyRoundTrip: Boolean = False): Boolean;
    { Builds every segment, field, component and sub-component now. }
    procedure ForceFullParse;
    { The whole message as text, each segment ended by the segment delimiter. }
    function SerializeMessage: string;
    { True if AText has the same segments as HL7Message, ignoring where the
      line breaks are and treating \Xhh\ escapes as the characters they stand for. }
    function IsSameAs(const AText: string): Boolean;

    { Value at a path such as PID.5.1. Raises EHL7Exception if the path is
      malformed or points at something that is not there. }
    function GetValue(const APath: string): string;
    { Sets the raw HL7 text at a path. Returns True if something was set. }
    function SetValue(const APath, AValue: string): Boolean;
    function IsComponentized(const APath: string): Boolean;
    function HasRepetitions(const APath: string): Boolean;
    function IsSubComponentized(const APath: string): Boolean;

    { Takes ownership of ASegment. Always True. }
    function AddNewSegment(ASegment: THL7Segment): Boolean;
    { Removes (and frees) the AIndex-th (0-based) segment called AName.
      False if there is none. }
    function RemoveSegment(const AName: string; AIndex: Integer = 0): Boolean;
    function Segments: TArray<THL7Segment>;
    function SegmentsNamed(const AName: string): TArray<THL7Segment>;
    { The first segment called AName. Raises EHL7Exception if there is none. }
    function DefaultSegment(const AName: string): THL7Segment;

    property HL7Message: string read FHL7Message write FHL7Message;
    property Version: string read FVersion;
    property MessageStructure: string read FMessageStructure;
    property MessageControlID: string read FMessageControlID;
    property ProcessingID: string read FProcessingID;
    property SegmentCount: Integer read FSegmentCount;
    property Encoding: THL7Encoding read FEncoding;
  end;

implementation

uses
  System.StrUtils,
  HL7Bridge.Core.Component,
  HL7Bridge.Core.SubComponent;

{ THL7Message }

constructor THL7Message.Create;
begin
  inherited Create;
  FEncoding := THL7Encoding.Create;
  FSegmentsByName := TObjectDictionary<string, TObjectList<THL7Segment>>.Create([doOwnsValues]);
  FOrdered := TList<THL7Segment>.Create;
end;

constructor THL7Message.Create(const AMessage: string);
begin
  Create;
  FHL7Message := AMessage;
end;

destructor THL7Message.Destroy;
begin
  // Segments first: they point at FEncoding.
  FOrdered.Free;
  FSegmentsByName.Free;
  FEncoding.Free;
  inherited;
end;

procedure THL7Message.ClearSegments;
begin
  FOrdered.Clear;         // forget the references first
  FSegmentsByName.Clear;  // then free the lists, which free the segments
  FSegmentCount := 0;
end;

{ ---- text helpers ---- }

class function THL7Message.NthPiece(const AText: string; ADelimiter: Char;
  AIndex: Integer): string;
var
  Start, Stop, I: Integer;
begin
  // Piece 0 is the text before the first delimiter. '' if there are not enough pieces.
  Start := 1;
  for I := 1 to AIndex do
  begin
    Stop := PosEx(ADelimiter, AText, Start);
    if Stop = 0 then
      Exit('');
    Start := Stop + 1;
  end;
  Stop := PosEx(ADelimiter, AText, Start);
  if Stop = 0 then
    Result := Copy(AText, Start, MaxInt)
  else
    Result := Copy(AText, Start, Stop - Start);
end;

class function THL7Message.IsLineBreakByte(const AHex: string): Boolean;
begin
  Result := (AHex = '0D') or (AHex = '0A') or (AHex = '0d') or (AHex = '0a');
end;

class function THL7Message.ContainsLineBreak(const AHex: string): Boolean;
var
  I: Integer;
begin
  Result := False;
  I := 1;
  while I < Length(AHex) do
  begin
    if IsLineBreakByte(Copy(AHex, I, 2)) then
      Exit(True);
    Inc(I, 2);
  end;
end;

class procedure THL7Message.Fail(const AKind, AQuery, AReason: string);
begin
  raise EHL7Exception.Create(AKind + ' not available - ' + AQuery + ' Error: ' + AReason);
end;

function THL7Message.DecomposeHex(const AHex: string): string;
var
  Esc: Char;
  I: Integer;
begin
  Esc := FEncoding.EscapeCharacter;
  // Only a longer, even-length sequence that contains a CR or LF byte is split.
  if (Length(AHex) <= 2) or (Length(AHex) mod 2 <> 0) or not ContainsLineBreak(AHex) then
    Exit(Esc + 'X' + AHex + Esc);

  Result := '';
  I := 1;
  while I < Length(AHex) do
  begin
    Result := Result + Esc + 'X' + Copy(AHex, I, 2) + Esc;
    Inc(I, 2);
  end;
end;

function THL7Message.NormalizeHex(var ASegments: TArray<string>;
  ADecomposeLineBreaks: Boolean): Boolean;
var
  Esc: Char;
  Builder: TStringBuilder;
  Seg, Hex: string;
  I, J, K, Len: Integer;
  Changed: Boolean;
begin
  Esc := FEncoding.EscapeCharacter;
  Result := False;

  for I := 0 to High(ASegments) do
  begin
    Seg := ASegments[I];
    if Pos(Esc, Seg) = 0 then
      Continue;

    Builder := TStringBuilder.Create;
    try
      Changed := False;
      Len := Length(Seg);
      J := 1; // Delphi strings are 1-based
      while J <= Len do
      begin
        if (Seg[J] = Esc) and (J < Len) and (Seg[J + 1] = 'X') then
        begin
          K := J + 2;
          while (K <= Len) and CharInSet(Seg[K], ['0'..'9', 'A'..'F', 'a'..'f']) do
            Inc(K);

          if (K <= Len) and (Seg[K] = Esc) and (K > J + 2) then
          begin
            Hex := Copy(Seg, J + 2, K - J - 2);
            if ADecomposeLineBreaks then
              Builder.Append(DecomposeHex(Hex))
            else if not IsLineBreakByte(Hex) then
              Builder.Append(THL7Encoding.DecodeHexString(Hex))
            else
              Builder.Append(Esc + 'X' + Hex + Esc);
            J := K + 1;
            Changed := True;
            Continue;
          end;
        end;
        Builder.Append(Seg[J]);
        Inc(J);
      end;

      if Changed then
      begin
        ASegments[I] := Builder.ToString;
        Result := True;
      end;
    finally
      Builder.Free;
    end;
  end;
end;

procedure THL7Message.NormalizeSegments;
var
  Builder: TStringBuilder;
  Seg: string;
begin
  // The message becomes its non-blank segments, each followed by one delimiter.
  Builder := TStringBuilder.Create;
  try
    for Seg in FAllSegments do
    begin
      Builder.Append(Seg);
      Builder.Append(FEncoding.SegmentDelimiter);
    end;
    FHL7Message := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure THL7Message.DecomposeMultibyteHexSequences;
var
  Segs: TArray<string>;
begin
  if (FEncoding.EscapeCharacter = #0) or (Length(FAllSegments) = 0) then
    Exit;
  Segs := Copy(FAllSegments);
  if NormalizeHex(Segs, True) then
  begin
    FAllSegments := Segs;
    NormalizeSegments;
  end;
end;

function THL7Message.SplitSegmentsKeepingBlanks(const AText: string): TArray<string>;
var
  Parts: TList<string>;
  Delims: string;
  Start, I: Integer;
begin
  // Cuts at every CR and LF and drops empty pieces, so the line-break style of
  // either text does not matter. (A piece of only spaces is kept: that is how
  // upstream compares.) Differs from upstream on purpose: it cuts only at the
  // message's own delimiter, so an LF copy of a CR message would never match.
  Delims := #13#10;
  Parts := TList<string>.Create;
  try
    Start := 1;
    for I := 1 to Length(AText) do
      if Pos(AText[I], Delims) > 0 then
      begin
        if I > Start then
          Parts.Add(Copy(AText, Start, I - Start));
        Start := I + 1;
      end;
    if Start <= Length(AText) then
      Parts.Add(Copy(AText, Start, MaxInt));
    Result := Parts.ToArray;
  finally
    Parts.Free;
  end;
end;

function THL7Message.IsSameAs(const AText: string): Boolean;
var
  Mine, Theirs: TArray<string>;
  I: Integer;
begin
  Mine := SplitSegmentsKeepingBlanks(FHL7Message);
  Theirs := SplitSegmentsKeepingBlanks(AText);
  NormalizeHex(Mine, False);
  Result := Length(Mine) = Length(Theirs);
  if Result then
    for I := 0 to High(Mine) do
      if Mine[I] <> Theirs[I] then
        Exit(False);
end;

{ ---- validation and parsing ---- }

procedure THL7Message.Validate;
var
  Msh, Seg, Code, MshNine, VersionText: string;
  NineParts: TArray<string>;
  Rep, FieldSeparators, I, FirstComponentEnd: Integer;
  FourthChar, FieldDelimiter: Char;
begin
  try
    if FHL7Message = '' then
      raise EHL7Exception.Create('No Message Found', EHL7Exception.BadMessage);

    // MSH + delimiters + 12 fields needs well over 20 characters
    if Length(FHL7Message) < 20 then
      raise EHL7Exception.Create(
        'Message Length too short: ' + IntToStr(Length(FHL7Message)) + ' chars.',
        EHL7Exception.BadMessage);

    if Copy(FHL7Message, 1, 3) <> 'MSH' then
      raise EHL7Exception.Create('MSH segment not found at the beginning of the message',
        EHL7Exception.BadMessage);

    FEncoding.EvaluateSegmentDelimiter(FHL7Message);

    FAllSegments := THL7MessageHelper.SplitMessage(FHL7Message);
    NormalizeSegments;

    // The five characters after "MSH": field separator, then MSH.2
    FEncoding.EvaluateDelimiters(Copy(FAllSegments[0], 4, 5));
    DecomposeMultibyteHexSequences;

    // Every segment name must be valid, and the 4th character of every segment
    // must be the field separator that MSH uses.
    FourthChar := FHL7Message[4];
    for Seg in FAllSegments do
    begin
      if Trim(Seg) = '' then
        Continue;
      if not THL7MessageHelper.TryParseSegmentRef(Copy(Seg, 1, 3), Code, Rep) then
        raise EHL7Exception.Create('Invalid segment name found: ' + Seg,
          EHL7Exception.BadMessage);
      if (Length(Seg) > 3) and (Seg[4] <> FourthChar) then
        raise EHL7Exception.Create('Invalid segment found: ' + Seg,
          EHL7Exception.BadMessage);
    end;

    Msh := FAllSegments[0];
    FieldDelimiter := FEncoding.FieldDelimiter;

    // MSH.12 is required, so MSH needs at least 11 field separators
    FieldSeparators := 0;
    for I := 1 to Length(Msh) do
      if Msh[I] = FieldDelimiter then
        Inc(FieldSeparators);
    if FieldSeparators < 11 then
      raise EHL7Exception.Create('MSH segment doesn''t contain all the required fields',
        EHL7Exception.BadMessage);

    // Piece n of "MSH|a|b|..." is MSH.(n+1): piece 11 is MSH.12, the version
    VersionText := FEncoding.Decode(NthPiece(Msh, FieldDelimiter, 11));
    FirstComponentEnd := Pos(FEncoding.ComponentDelimiter, VersionText);
    if FirstComponentEnd = 0 then
      FVersion := VersionText
    else
      FVersion := Copy(VersionText, 1, FirstComponentEnd - 1);

    // MSH.9: message type and trigger event
    MshNine := FEncoding.Decode(NthPiece(Msh, FieldDelimiter, 8));
    if MshNine = '' then
      raise EHL7Exception.Create('MSH.9 not available', EHL7Exception.UnsupportedMessageType);
    NineParts := THL7MessageHelper.SplitString(MshNine, FEncoding.ComponentDelimiter);
    if Length(NineParts) >= 3 then
      FMessageStructure := NineParts[2]
    else if NineParts[0] = 'ACK' then
      FMessageStructure := 'ACK'
    else if Length(NineParts) = 2 then
      FMessageStructure := NineParts[0] + '_' + NineParts[1]
    else
      raise EHL7Exception.Create('Message Type & Trigger Event value not found in message',
        EHL7Exception.UnsupportedMessageType);

    // MSH.10: control id, required
    FMessageControlID := FEncoding.Decode(NthPiece(Msh, FieldDelimiter, 9));
    if FMessageControlID = '' then
      raise EHL7Exception.Create(
        'Error occurred while accessing MSH.10 - MSH.10 - Message Control ID not found',
        EHL7Exception.RequiredFieldMissing);

    // MSH.11: processing id, required
    FProcessingID := FEncoding.Decode(NthPiece(Msh, FieldDelimiter, 10));
    if FProcessingID = '' then
      raise EHL7Exception.Create(
        'Error occurred while accessing MSH.11 - MSH.11 - Processing ID not found',
        EHL7Exception.RequiredFieldMissing);
  except
    on E: Exception do
      // Same as upstream: whatever went wrong is reported as a bad message.
      raise EHL7Exception.Create(
        'Failed to validate the message with error - ' + E.Message,
        EHL7Exception.BadMessage);
  end;
end;

function THL7Message.ParseMessage(ABypassValidation: Boolean;
  AVerifyRoundTrip: Boolean): Boolean;
var
  Text, Serialized: string;
  Segment: THL7Segment;
begin
  Result := False;

  if not ABypassValidation then
    Validate; // raises EHL7Exception with BadMessage

  try
    if ABypassValidation then
      FAllSegments := THL7MessageHelper.SplitMessage(FHL7Message);

    ClearSegments;

    for Text in FAllSegments do
    begin
      if Trim(Text) = '' then
        Continue;
      if Length(Text) < 3 then
        raise EHL7Exception.Create('Segment name needs 3 characters: ' + Text);

      Segment := THL7Segment.Create(Copy(Text, 1, 3), FEncoding);
      Segment.Value := Text;
      AddNewSegment(Segment); // the message owns it from here
    end;

    if AVerifyRoundTrip then
    begin
      Serialized := SerializeMessage;
      if Serialized = '' then
        raise EHL7Exception.Create('Unable to serialize to original message - ',
          EHL7Exception.ParsingError);
      FEncoding.EvaluateSegmentDelimiter(FHL7Message);
      Result := IsSameAs(Serialized);
    end
    else
    begin
      if FSegmentCount = 0 then
        raise EHL7Exception.Create('Unable to serialize to original message - ',
          EHL7Exception.ParsingError);
      // Validation is what finds the segment delimiter; if it was skipped, find it now
      if ABypassValidation then
        FEncoding.EvaluateSegmentDelimiter(FHL7Message);
      Result := True;
    end;
  except
    on E: Exception do
      raise EHL7Exception.Create(
        'Failed to parse the message with error - ' + E.Message,
        EHL7Exception.ParsingError);
  end;
end;

procedure THL7Message.ForceFullParse;
var
  Segment: THL7Segment;
begin
  for Segment in FOrdered do
    Segment.ParseAll;
end;

function THL7Message.SerializeMessage: string;
var
  Builder: TStringBuilder;
  Segment: THL7Segment;
begin
  Builder := TStringBuilder.Create;
  try
    try
      for Segment in FOrdered do
        Segment.SerializeSegment(Builder);
    except
      on E: Exception do
        raise EHL7Exception.Create(
          'Failed to serialize the message with error - ' + E.Message,
          EHL7Exception.SerializationError);
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

{ ---- segments ---- }

function THL7Message.AddNewSegment(ASegment: THL7Segment): Boolean;
var
  List: TObjectList<THL7Segment>;
begin
  ASegment.SequenceNo := FSegmentCount;
  if not FSegmentsByName.TryGetValue(ASegment.Name, List) then
  begin
    List := TObjectList<THL7Segment>.Create(True);
    FSegmentsByName.Add(ASegment.Name, List); // the dictionary owns the list
  end;
  List.Add(ASegment);
  FOrdered.Add(ASegment);
  Inc(FSegmentCount);
  Result := True;
end;

function THL7Message.RemoveSegment(const AName: string; AIndex: Integer): Boolean;
var
  List: TObjectList<THL7Segment>;
begin
  Result := False;
  if not FSegmentsByName.TryGetValue(AName, List) then
    Exit;
  if (AIndex < 0) or (AIndex >= List.Count) then
    Exit;
  FOrdered.Remove(List[AIndex]);
  List.Delete(AIndex); // frees the segment
  Dec(FSegmentCount);
  Result := True;
end;

function THL7Message.Segments: TArray<THL7Segment>;
begin
  Result := FOrdered.ToArray;
end;

function THL7Message.SegmentsNamed(const AName: string): TArray<THL7Segment>;
var
  List: TObjectList<THL7Segment>;
begin
  if FSegmentsByName.TryGetValue(AName, List) then
    Result := List.ToArray
  else
    Result := nil;
end;

function THL7Message.DefaultSegment(const AName: string): THL7Segment;
var
  List: TObjectList<THL7Segment>;
begin
  if (not FSegmentsByName.TryGetValue(AName, List)) or (List.Count = 0) then
    raise EHL7Exception.Create('Sequence contains no matching element');
  Result := List[0];
end;

{ ---- paths ---- }

function THL7Message.ParseQuery(const AQuery: string; out AParts: TArray<string>): Boolean;
var
  Code: string;
  Rep, FieldIndex, Index: Integer;
  I: Integer;
begin
  Result := False;
  AParts := THL7MessageHelper.SplitString(AQuery, '.');
  if (Length(AParts) < 2) or (Length(AParts) > 4) then
    Exit;
  if not THL7MessageHelper.TryParseSegmentRef(AParts[0], Code, Rep) then
    Exit;
  if not THL7MessageHelper.TryParseFieldRef(AParts[1], FieldIndex, Rep) then
    Exit;
  for I := 2 to High(AParts) do
    if not THL7MessageHelper.TryParse1To999(AParts[I], Index) then
      Exit;
  Result := True;
end;

function THL7Message.FindSegment(const APart, AQuery: string): THL7Segment;
var
  Code: string;
  Rep: Integer;
  List: TObjectList<THL7Segment>;
begin
  THL7MessageHelper.TryParseSegmentRef(APart, Code, Rep); // already validated
  if not FSegmentsByName.TryGetValue(Code, List) then
    raise EHL7Exception.Create('Segment name not available: ' + AQuery);
  if Rep > 0 then
    Dec(Rep); // 'OBX(2)' is the second one; no occurrence means the first
  if Rep >= List.Count then
    raise EHL7Exception.Create('Segment occurrence not available: ' + AQuery);
  Result := List[Rep];
end;

function THL7Message.FindField(ASegment: THL7Segment; const AFieldRef: string;
  out AReason: string): THL7Field;
var
  FieldIndex, Repetition: Integer;
  Field: THL7Field;
begin
  Result := nil;
  AReason := '';
  if not THL7MessageHelper.TryParseFieldRef(AFieldRef, FieldIndex, Repetition) then
  begin
    AReason := 'Invalid field index';
    Exit;
  end;
  if not ASegment.TryGetField(FieldIndex, Field) then
  begin
    AReason := 'field ' + IntToStr(FieldIndex) + ' does not exist in ' + ASegment.Name;
    Exit;
  end;

  if Repetition > 0 then
    Dec(Repetition); // '3(2)' is the second repetition; none means the first

  if Field.HasRepetitions then
  begin
    if not Field.TryGetRepetition(Repetition + 1, Result) then
      AReason := 'repetition ' + IntToStr(Repetition + 1) + ' does not exist';
  end
  else if Repetition = 0 then
    Result := Field
  else
    AReason := 'the field has no repetition ' + IntToStr(Repetition + 1);
end;

function THL7Message.GetFieldOrFail(const AParts: TArray<string>;
  const AQuery: string): THL7Field;
var
  Reason: string;
begin
  Result := FindField(FindSegment(AParts[0], AQuery), AParts[1], Reason);
  if Result = nil then
    Fail('Field', AQuery, Reason);
end;

function THL7Message.GetValue(const APath: string): string;
var
  Parts: TArray<string>;
  Field: THL7Field;
  Component: THL7Component;
  SubComponent: THL7SubComponent;
  Index, SubIndex: Integer;
begin
  if not ParseQuery(APath, Parts) then
    raise EHL7Exception.Create('Request format is not valid: ' + APath);

  Field := GetFieldOrFail(Parts, APath);
  if Length(Parts) = 2 then
    Exit(Field.Value);

  THL7MessageHelper.TryParse1To999(Parts[2], Index);
  if not Field.TryGetComponent(Index, Component) then
    Fail('Component', APath, 'component ' + IntToStr(Index) + ' does not exist');
  if Length(Parts) = 3 then
    Exit(Component.Value);

  THL7MessageHelper.TryParse1To999(Parts[3], SubIndex);
  if not Component.TryGetSubComponent(SubIndex, SubComponent) then
    Fail('SubComponent', APath, 'sub-component ' + IntToStr(SubIndex) + ' does not exist');
  Result := SubComponent.Value;
end;

function THL7Message.SetValue(const APath, AValue: string): Boolean;
var
  Parts: TArray<string>;
  Code, Reason: string;
  Rep, Index, SubIndex, I: Integer;
  List: TObjectList<THL7Segment>;
  Field: THL7Field;
  Component: THL7Component;
  SubComponent: THL7SubComponent;
begin
  Result := False;
  if not ParseQuery(APath, Parts) then
    raise EHL7Exception.Create('Request format is not valid');

  THL7MessageHelper.TryParseSegmentRef(Parts[0], Code, Rep);
  if not FSegmentsByName.TryGetValue(Code, List) then
    raise EHL7Exception.Create('Segment name not available');
  if (Rep > 0) and (Rep > List.Count) then
    raise EHL7Exception.Create('Segment occurrence not available: ' + APath);

  for I := 0 to List.Count - 1 do
  begin
    // 'OBX(2).3' sets only the second OBX; 'OBX.3' sets all of them
    if (Rep > 0) and (I <> Rep - 1) then
      Continue;

    Field := FindField(List[I], Parts[1], Reason);
    if Field = nil then
      Fail('Field', APath, Reason);

    if Length(Parts) = 2 then
      Field.Value := AValue
    else
    begin
      THL7MessageHelper.TryParse1To999(Parts[2], Index);
      if not Field.TryGetComponent(Index, Component) then
        Fail('Component', APath, 'component ' + IntToStr(Index) + ' does not exist');
      if Length(Parts) = 3 then
        Component.Value := AValue
      else
      begin
        THL7MessageHelper.TryParse1To999(Parts[3], SubIndex);
        if not Component.TryGetSubComponent(SubIndex, SubComponent) then
          Fail('SubComponent', APath,
            'sub-component ' + IntToStr(SubIndex) + ' does not exist');
        SubComponent.Value := AValue;
      end;
    end;
    Result := True;
  end;
end;

function THL7Message.IsComponentized(const APath: string): Boolean;
var
  Parts: TArray<string>;
begin
  if not ParseQuery(APath, Parts) then
    raise EHL7Exception.Create('Request format is not valid');
  Result := GetFieldOrFail(Parts, APath).IsComponentized;
end;

function THL7Message.HasRepetitions(const APath: string): Boolean;
var
  Parts: TArray<string>;
  Field: THL7Field;
  FieldIndex, Repetition: Integer;
begin
  if not ParseQuery(APath, Parts) then
    raise EHL7Exception.Create('Request format is not valid');

  // Look at the field itself, not at one of its repetitions
  THL7MessageHelper.TryParseFieldRef(Parts[1], FieldIndex, Repetition);
  if not FindSegment(Parts[0], APath).TryGetField(FieldIndex, Field) then
    Fail('Field', APath, 'field ' + IntToStr(FieldIndex) + ' does not exist');
  Result := Field.HasRepetitions and (Field.Repetitions.Count > 1);
end;

function THL7Message.IsSubComponentized(const APath: string): Boolean;
var
  Parts: TArray<string>;
  Field: THL7Field;
  Component: THL7Component;
  Index: Integer;
begin
  if not ParseQuery(APath, Parts) then
    raise EHL7Exception.Create('Request format is not valid');
  if Length(Parts) < 3 then
    raise EHL7Exception.Create('Component not identified in request');

  Field := GetFieldOrFail(Parts, APath);
  THL7MessageHelper.TryParse1To999(Parts[2], Index);
  if not Field.TryGetComponent(Index, Component) then
    Fail('Component', APath, 'component ' + IntToStr(Index) + ' does not exist');
  Result := Component.IsSubComponentized;
end;

end.
