{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.MessageHelper;

{ Port of the parts of MessageHelper.cs that the message class needs: cutting a
  message into segment lines, and reading path pieces such as "PID", "5(2)" and "3".

  Not ported: date parsing, MLLP framing and ExtractMessages, the SplitString
  overloads (Delphi has SplitString in System.StrUtils), and GetSegmentName
  (upstream uses it only to reuse string instances; it returns the same text). }

interface

type
  THL7MessageHelper = class
  public
    { Cuts AMessage at CR, LF, CRLF or LFCR. Lines that are empty or only
      white space are dropped. }
    class function SplitMessage(const AMessage: string): TArray<string>;
    { Cuts AText at every ADelimiter. '' gives one empty part. }
    class function SplitString(const AText: string; ADelimiter: Char): TArray<string>;
    { 1 to 999, no sign, no leading zero. }
    class function TryParse1To999(const AText: string; out AValue: Integer): Boolean;
    { A field number with an optional repetition: '5', '5(2)', '5[2]'.
      ARepIndex is 0 when none is given. }
    class function TryParseFieldRef(const AText: string; out AFieldIndex, ARepIndex: Integer): Boolean;
    { A segment name with an optional occurrence: 'PID', 'OBX(3)', 'OBX[3]'.
      The name is 3 characters: two capital letters, then a capital or 1-9. }
    class function TryParseSegmentRef(const AText: string; out ASegmentCode: string;
      out ARepIndex: Integer): Boolean;
  private
    class function TryParseBracketRepetition(const ATail: string; out ARepIndex: Integer): Boolean;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Generics.Collections;

class function THL7MessageHelper.SplitMessage(const AMessage: string): TArray<string>;
var
  Lines: TList<string>;
  Start, I, Len: Integer;
  Line: string;
begin
  Lines := TList<string>.Create;
  try
    Len := Length(AMessage);
    Start := 1; // Delphi strings are 1-based
    I := 1;
    while I <= Len do
    begin
      if (AMessage[I] = #13) or (AMessage[I] = #10) then
      begin
        Line := Copy(AMessage, Start, I - Start);
        if Trim(Line) <> '' then
          Lines.Add(Line);
        // CRLF and LFCR are one delimiter, not two
        if (I < Len) and
           (((AMessage[I] = #13) and (AMessage[I + 1] = #10)) or
            ((AMessage[I] = #10) and (AMessage[I + 1] = #13))) then
          Inc(I);
        Start := I + 1;
      end;
      Inc(I);
    end;
    Line := Copy(AMessage, Start, MaxInt); // the last line, if no delimiter ends it
    if Trim(Line) <> '' then
      Lines.Add(Line);
    Result := Lines.ToArray;
  finally
    Lines.Free;
  end;
end;

class function THL7MessageHelper.SplitString(const AText: string; ADelimiter: Char): TArray<string>;
var
  Parts: TList<string>;
  Start, Stop: Integer;
begin
  Parts := TList<string>.Create;
  try
    Start := 1;
    repeat
      Stop := PosEx(ADelimiter, AText, Start);
      if Stop = 0 then
        Parts.Add(Copy(AText, Start, MaxInt))
      else
      begin
        Parts.Add(Copy(AText, Start, Stop - Start));
        Start := Stop + 1;
      end;
    until Stop = 0;
    Result := Parts.ToArray;
  finally
    Parts.Free;
  end;
end;

class function THL7MessageHelper.TryParse1To999(const AText: string; out AValue: Integer): Boolean;
var
  I: Integer;
begin
  AValue := 0;
  Result := False;
  if (Length(AText) < 1) or (Length(AText) > 3) then
    Exit;
  if (AText[1] < '1') or (AText[1] > '9') then
    Exit;
  for I := 2 to Length(AText) do
    if (AText[I] < '0') or (AText[I] > '9') then
      Exit;
  AValue := StrToInt(AText);
  Result := True;
end;

class function THL7MessageHelper.TryParseBracketRepetition(const ATail: string;
  out ARepIndex: Integer): Boolean;
var
  Close: Char;
  Digits: string;
  I: Integer;
begin
  ARepIndex := 0;
  Result := False;
  // Shortest valid tail is '(1)' or '[1]'
  if Length(ATail) < 3 then
    Exit;
  if ATail[1] = '(' then
    Close := ')'
  else if ATail[1] = '[' then
    Close := ']'
  else
    Exit;
  if ATail[Length(ATail)] <> Close then
    Exit;
  Digits := Copy(ATail, 2, Length(ATail) - 2);
  for I := 1 to Length(Digits) do
    if (Digits[I] < '0') or (Digits[I] > '9') then
      Exit;
  // Up to 9 digits fit an Integer; upstream would overflow silently, we refuse
  if Length(Digits) > 9 then
    Exit;
  ARepIndex := StrToInt(Digits);
  Result := True;
end;

class function THL7MessageHelper.TryParseFieldRef(const AText: string;
  out AFieldIndex, ARepIndex: Integer): Boolean;
var
  I: Integer;
begin
  AFieldIndex := 0;
  ARepIndex := 0;
  Result := False;
  if AText = '' then
    Exit;

  I := 1;
  while (I <= Length(AText)) and (AText[I] >= '0') and (AText[I] <= '9') do
    Inc(I);
  if I = 1 then
    Exit; // no digits
  if I - 1 > 9 then
    Exit;
  AFieldIndex := StrToInt(Copy(AText, 1, I - 1));

  if I > Length(AText) then
    Exit(True);
  Result := TryParseBracketRepetition(Copy(AText, I, MaxInt), ARepIndex);
end;

class function THL7MessageHelper.TryParseSegmentRef(const AText: string;
  out ASegmentCode: string; out ARepIndex: Integer): Boolean;
begin
  ASegmentCode := '';
  ARepIndex := 0;
  Result := False;
  if Length(AText) < 3 then
    Exit;
  if (AText[1] < 'A') or (AText[1] > 'Z') then
    Exit;
  if (AText[2] < 'A') or (AText[2] > 'Z') then
    Exit;
  if not (((AText[3] >= 'A') and (AText[3] <= 'Z')) or
          ((AText[3] >= '1') and (AText[3] <= '9'))) then
    Exit;

  ASegmentCode := Copy(AText, 1, 3);
  if Length(AText) = 3 then
    Exit(True);
  Result := TryParseBracketRepetition(Copy(AText, 4, MaxInt), ARepIndex);
  if not Result then
    ASegmentCode := '';
end;

end.
