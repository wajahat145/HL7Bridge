{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Encoding;

{ Port of HL7Encoding.cs: the delimiters of a message, and the escaping and
  unescaping of text that contains them.

  Differences from upstream, on purpose:
  - No SearchValues / Span / stackalloc. Those are .NET speed tricks. This port
    walks the string one character at a time. The results are the same.
  - Encode(null) is not ported. A Delphi string cannot be nil in a way that
    differs from an empty string, so '' stays ''. PresentButNull is kept as a
    property for the field classes to use later.
  - AppendReencoded (a speed shortcut for Encode(Decode(raw))) is not ported.
  - EvaluateDelimiters raises EHL7Exception when given fewer than 5 characters.
    Upstream would throw an index error.
  - Hex escapes (\Xhh..\) accept only the digits 0-9 A-F a-f. Upstream's number
    parser also tolerates surrounding spaces.
  - Indexes: Delphi strings are 1-based, upstream is 0-based. }

interface

uses
  System.SysUtils,
  HL7Bridge.Core.Exceptions;

type
  THL7Encoding = class
  private
    FFieldDelimiter: Char;
    FComponentDelimiter: Char;
    FRepeatDelimiter: Char;
    FEscapeCharacter: Char;
    FSubComponentDelimiter: Char;
    FSegmentDelimiter: string;
    FPresentButNull: string;
    function GetAllDelimiters: string;
  public
    { Defaults: | ^ ~ \ & as in MSH.2 "^~\&", segments end with CR. }
    constructor Create;

    { Sets the five delimiters from the characters that follow "MSH": the field
      separator, then MSH.2. Standard input is '|^~\&'. If MSH.2 leaves out the
      escape character ('|^~&|') the escape is switched off (#0) and the fifth
      character is the sub-component delimiter. }
    procedure EvaluateDelimiters(const ADelimiters: string);

    { Finds which of CRLF, LFCR, CR, LF separates the segments of AMessage.
      Raises EHL7Exception (BadMessage) if none is present. }
    procedure EvaluateSegmentDelimiter(const AMessage: string);

    { Replaces delimiters, CR, LF and <B> </B> <BR> with HL7 escape sequences. }
    function Encode(const AValue: string): string;

    { Turns escape sequences back into text. Unknown sequences keep their text. }
    function Decode(const AEncoded: string): string;

    { "0D0A" becomes CR LF. Invalid or odd-length hex gives ''. }
    class function DecodeHexString(const AHex: string): string;

    property FieldDelimiter: Char read FFieldDelimiter write FFieldDelimiter;
    property ComponentDelimiter: Char read FComponentDelimiter write FComponentDelimiter;
    property RepeatDelimiter: Char read FRepeatDelimiter write FRepeatDelimiter;
    property EscapeCharacter: Char read FEscapeCharacter write FEscapeCharacter;
    property SubComponentDelimiter: Char read FSubComponentDelimiter write FSubComponentDelimiter;
    property SegmentDelimiter: string read FSegmentDelimiter write FSegmentDelimiter;
    property PresentButNull: string read FPresentButNull write FPresentButNull;
    { Field, component, repeat, escape (left out when #0), sub-component. }
    property AllDelimiters: string read GetAllDelimiters;
  end;

implementation

uses
  System.StrUtils;

const
  { Tried in this order, as upstream does. }
  SegmentDelimiterCandidates: array[0..3] of string = (#13#10, #10#13, #13, #10);

function HexDigitValue(AChar: Char): Integer;
begin
  case AChar of
    '0'..'9': Result := Ord(AChar) - Ord('0');
    'A'..'F': Result := Ord(AChar) - Ord('A') + 10;
    'a'..'f': Result := Ord(AChar) - Ord('a') + 10;
  else
    Result := -1;
  end;
end;

{ Appends the text for a run of hex pairs. Appends nothing if the run is empty,
  has an odd length, or contains a character that is not a hex digit.
  ABuilder is owned by the caller. }
procedure AppendDecodedHex(const AHex: string; ABuilder: TStringBuilder);
var
  Bytes: TBytes;
  I, HighNibble, LowNibble: Integer;
begin
  if (AHex = '') or Odd(Length(AHex)) then
    Exit;

  SetLength(Bytes, Length(AHex) div 2);
  for I := 0 to Length(Bytes) - 1 do
  begin
    { Strings are 1-based, the byte array is 0-based. Converted here, once. }
    HighNibble := HexDigitValue(AHex[I * 2 + 1]);
    LowNibble := HexDigitValue(AHex[I * 2 + 2]);
    if (HighNibble < 0) or (LowNibble < 0) then
      Exit;
    Bytes[I] := (HighNibble shl 4) or LowNibble;
  end;

  if Length(Bytes) = 1 then
    ABuilder.Append(Char(Bytes[0]))                 // one byte: that character code
  else if (Length(Bytes) = 2) and (Bytes[0] = 0) then
    ABuilder.Append(Char(Bytes[1]))                 // 00hh: same as one byte
  else
    ABuilder.Append(TEncoding.UTF8.GetString(Bytes)); // several bytes: UTF-8 text
end;

{ THL7Encoding }

constructor THL7Encoding.Create;
begin
  inherited Create;
  FFieldDelimiter := '|';
  FComponentDelimiter := '^';
  FRepeatDelimiter := '~';
  FEscapeCharacter := '\';
  FSubComponentDelimiter := '&';
  FSegmentDelimiter := #13;
  FPresentButNull := '""';
end;

function THL7Encoding.GetAllDelimiters: string;
begin
  Result := string(FFieldDelimiter) + FComponentDelimiter + FRepeatDelimiter;
  if FEscapeCharacter <> #0 then
    Result := Result + FEscapeCharacter;
  Result := Result + FSubComponentDelimiter;
end;

procedure THL7Encoding.EvaluateDelimiters(const ADelimiters: string);
begin
  if Length(ADelimiters) < 5 then
    raise EHL7Exception.Create('Delimiters need 5 characters, got ' + IntToStr(Length(ADelimiters)),
      EHL7Exception.BadMessage);

  { Upstream indexes 0..4. Delphi strings start at 1, so 1..5. }
  FFieldDelimiter := ADelimiters[1];
  FComponentDelimiter := ADelimiters[2];
  FRepeatDelimiter := ADelimiters[3];

  if ADelimiters[5] = FFieldDelimiter then
  begin
    { MSH.2 had only four characters: no escape character was given. }
    FEscapeCharacter := #0;
    FSubComponentDelimiter := ADelimiters[4];
  end
  else
  begin
    FEscapeCharacter := ADelimiters[4];
    FSubComponentDelimiter := ADelimiters[5];
  end;
end;

procedure THL7Encoding.EvaluateSegmentDelimiter(const AMessage: string);
var
  Candidate: string;
begin
  for Candidate in SegmentDelimiterCandidates do
    if Pos(Candidate, AMessage) > 0 then
    begin
      FSegmentDelimiter := Candidate;
      Exit;
    end;

  raise EHL7Exception.Create('Segment delimiter not found in message', EHL7Exception.BadMessage);
end;

function THL7Encoding.Encode(const AValue: string): string;
var
  Builder: TStringBuilder;
  I: Integer;
  C: Char;
begin
  if AValue = '' then
    Exit('');

  Builder := TStringBuilder.Create(Length(AValue) + 8); // we own it, freed below
  try
    I := 1;
    while I <= Length(AValue) do
    begin
      C := AValue[I];

      if (C = '<') and (Copy(AValue, I, 3) = '<B>') then
      begin
        Builder.Append(FEscapeCharacter).Append('H').Append(FEscapeCharacter);
        Inc(I, 3);
        Continue;
      end;
      if (C = '<') and (Copy(AValue, I, 4) = '</B>') then
      begin
        Builder.Append(FEscapeCharacter).Append('N').Append(FEscapeCharacter);
        Inc(I, 4);
        Continue;
      end;
      if (C = '<') and (Copy(AValue, I, 4) = '<BR>') then
      begin
        Builder.Append(FEscapeCharacter).Append('.br').Append(FEscapeCharacter);
        Inc(I, 4);
        Continue;
      end;

      { Same order as upstream matters when two delimiters are equal. }
      if C = FComponentDelimiter then
        Builder.Append(FEscapeCharacter).Append('S').Append(FEscapeCharacter)
      else if C = FEscapeCharacter then
        Builder.Append(FEscapeCharacter).Append('E').Append(FEscapeCharacter)
      else if C = FFieldDelimiter then
        Builder.Append(FEscapeCharacter).Append('F').Append(FEscapeCharacter)
      else if C = FRepeatDelimiter then
        Builder.Append(FEscapeCharacter).Append('R').Append(FEscapeCharacter)
      else if C = FSubComponentDelimiter then
        Builder.Append(FEscapeCharacter).Append('T').Append(FEscapeCharacter)
      else if (C = #10) or (C = #13) then
        Builder.Append(FEscapeCharacter).Append('X').Append(IntToHex(Ord(C), 2)).Append(FEscapeCharacter)
      else
        Builder.Append(C);

      Inc(I);
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

function THL7Encoding.Decode(const AEncoded: string): string;
var
  Builder: TStringBuilder;
  I, ClosePos: Integer;
  C: Char;
  Seq: string;
begin
  { Nothing to do: empty, no escape character, or only blanks. }
  if (AEncoded = '') or (Pos(FEscapeCharacter, AEncoded) = 0) or (Trim(AEncoded) = '') then
    Exit(AEncoded);

  Builder := TStringBuilder.Create(Length(AEncoded)); // we own it, freed below
  try
    I := 1;
    while I <= Length(AEncoded) do
    begin
      C := AEncoded[I];
      if C <> FEscapeCharacter then
      begin
        Builder.Append(C);
        Inc(I);
        Continue;
      end;

      { C is an escape character. A lone one at the very end stays as it is. }
      if I = Length(AEncoded) then
      begin
        Builder.Append(C);
        Break;
      end;

      { Look for the closing escape character. }
      ClosePos := PosEx(FEscapeCharacter, AEncoded, I + 1);
      if ClosePos = 0 then
      begin
        { Never closed: keep the escape character and the character after it. }
        Builder.Append(C).Append(AEncoded[I + 1]);
        Inc(I, 2);
        Continue;
      end;

      Seq := Copy(AEncoded, I + 1, ClosePos - I - 1);
      I := ClosePos + 1;

      if Seq = '' then
        Continue; // two escape characters in a row: dropped, as upstream does

      if Seq = 'H' then
        Builder.Append('<B>')
      else if Seq = 'N' then
        Builder.Append('</B>')
      else if Seq = 'F' then
        Builder.Append(FFieldDelimiter)
      else if Seq = 'S' then
        Builder.Append(FComponentDelimiter)
      else if Seq = 'T' then
        Builder.Append(FSubComponentDelimiter)
      else if Seq = 'R' then
        Builder.Append(FRepeatDelimiter)
      else if Seq = 'E' then
        Builder.Append(FEscapeCharacter)
      else if Seq = '.br' then
        Builder.Append('<BR>')
      else if (Length(Seq) > 1) and ((Seq[1] = 'X') or (Seq[1] = 'x')) then
        AppendDecodedHex(Copy(Seq, 2, MaxInt), Builder)
      else
        Builder.Append(Seq); // unknown sequence: keep its text
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

class function THL7Encoding.DecodeHexString(const AHex: string): string;
var
  Builder: TStringBuilder;
begin
  if AHex = '' then
    Exit('');

  Builder := TStringBuilder.Create(Length(AHex) div 2); // we own it, freed below
  try
    AppendDecodedHex(AHex, Builder);
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

end.
