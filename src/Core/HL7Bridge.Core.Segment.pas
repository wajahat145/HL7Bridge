{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Segment;

{ Port of Segment.cs and the helper FieldCollection.cs: one line of a message,
  such as PID|1||123^^^MRN||Smith^John. The text before the first '|' is the
  name, the rest is split on '|' into fields.

  Numbering: Fields[i] is field i+1 of the segment, so FieldAt(5) is PID.5.
  MSH is special: the '|' that follows "MSH" IS field MSH.1, so MSH.1 is a
  synthetic field holding the separator, MSH.2 is the "^~\&" delimiters field
  (kept whole, never decoded), and MSH.3 is the first real field after it.

  Differences from upstream, on purpose:
  - FieldCollection is not a class here. Its position insert (padding with
    blank fields) lives in AddNewField, and the lookup that gives nil past the
    end lives in FieldAt. The list is a TObjectList: the segment owns its fields.
  - Ownership: AddNewField(AField) takes ownership only when it returns
    normally. If it raises, you still own the field.
  - Fields(n) is FieldAt(n); GetAllFields() is the property Fields.
    GetSequenceNo / SequenceNo is one property.
  - FieldAt keeps upstream's rule: nil past the end, EHL7Exception below 1.
    TryGetField returns False below 1 where upstream throws.
  - Parsing clears the field list first. Upstream appends, so setting Value
    twice would duplicate every field.
  - DeepCopy is made from the written text of the segment (name and fields),
    so it includes edits made after parsing and keeps escape sequences.
    Upstream copies the decoded Value, which loses both.
  - Not ported: SerializeSegmentAsync, the slice constructor. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Element,
  HL7Bridge.Core.Field;

type
  THL7Segment = class(THL7Element)
  private
    FFields: TObjectList<THL7Field>; // owns its items
    FName: string;
    FSequenceNo: Integer;
    function GetFieldList: TObjectList<THL7Field>;
    function GetFields: TObjectList<THL7Field>;
    procedure AppendBody(ABuilder: TStringBuilder);
  protected
    procedure ProcessValue; override;
  public
    { An empty segment with no name yet. }
    constructor Create(AEncoding: THL7Encoding); overload;
    { AName is e.g. 'MSH' or 'PID'. Set Value afterwards to fill it from text. }
    constructor Create(const AName: string; AEncoding: THL7Encoding); overload;
    destructor Destroy; override;

    { A new, independent segment with the same name, encoding and fields.
      The caller owns the result. }
    function DeepCopy: THL7Segment;

    procedure AddEmptyField;
    { Adds a field with AContent as its raw text, at the end (APosition < 0)
      or at the 1-based position. Raises EHL7Exception if APosition is 0. }
    procedure AddNewField(const AContent: string; APosition: Integer = -1); overload;
    { AIsDelimiters marks the field as a delimiters field: never decoded or split. }
    procedure AddNewField(const AContent: string; AIsDelimiters: Boolean); overload;
    { Puts AField at the 1-based position (APosition < 0 means the end). An
      existing field there is replaced and freed. Past the end, blank fields
      fill the gap. Takes ownership when it returns. Always True. }
    function AddNewField(AField: THL7Field; APosition: Integer = -1): Boolean; overload;

    { The field at the 1-based position, nil past the end, EHL7Exception below 1. }
    function FieldAt(APosition: Integer): THL7Field;
    function TryGetField(APosition: Integer; out AField: THL7Field): Boolean;
    { Owned by this segment: do not free the list or its items. }
    property Fields: TObjectList<THL7Field> read GetFields;

    { Writes name, fields and the segment delimiter. }
    procedure SerializeSegment(ABuilder: TStringBuilder);
    { Builds every child now instead of on first use. }
    procedure ParseAll;

    property Name: string read FName write FName;
    property SequenceNo: Integer read FSequenceNo write FSequenceNo;
  end;

implementation

uses
  System.StrUtils;

constructor THL7Segment.Create(AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
end;

constructor THL7Segment.Create(const AName: string; AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
  FName := AName;
end;

destructor THL7Segment.Destroy;
begin
  FFields.Free; // Free is safe on nil
  inherited;
end;

function THL7Segment.GetFieldList: TObjectList<THL7Field>;
begin
  // No EnsureParsed: ProcessValue itself needs the list.
  if FFields = nil then
    FFields := TObjectList<THL7Field>.Create(True);
  Result := FFields;
end;

function THL7Segment.GetFields: TObjectList<THL7Field>;
begin
  EnsureParsed;
  Result := GetFieldList;
end;

procedure THL7Segment.ProcessValue;
var
  List: TObjectList<THL7Field>;
  Raw, Part: string;
  Delim: Char;
  FirstDelim, Start, Stop: Integer;
  IsMsh: Boolean;
begin
  List := GetFieldList;
  List.Clear;

  Raw := RawValue;
  Delim := Encoding.FieldDelimiter;

  // The text before the first delimiter is the segment name, not a field.
  FirstDelim := Pos(Delim, Raw);
  if FirstDelim = 0 then
    Exit;

  Start := FirstDelim + 1; // Delphi strings are 1-based
  IsMsh := FName = 'MSH';

  repeat
    Stop := PosEx(Delim, Raw, Start);
    if Stop = 0 then
      Part := Copy(Raw, Start, MaxInt)
    else
      Part := Copy(Raw, Start, Stop - Start);

    // For MSH the first piece after the name is MSH.2, the delimiters field.
    List.Add(THL7Field.Create(Part, Encoding, IsMsh and (List.Count = 0)));

    if Stop <> 0 then
      Start := Stop + 1;
  until Stop = 0;

  if IsMsh then
    // MSH.1 is the separator itself, so it goes in front of MSH.2.
    List.Insert(0, THL7Field.Create(Encoding.FieldDelimiter, Encoding, True));
end;

procedure THL7Segment.AppendBody(ABuilder: TStringBuilder);
var
  List: TObjectList<THL7Field>;
  StartField, I: Integer;
begin
  ABuilder.Append(FName);

  List := Fields;
  if List.Count > 0 then
    ABuilder.Append(Encoding.FieldDelimiter);

  // MSH.1 is the separator that was just written, so MSH starts at MSH.2.
  if FName = 'MSH' then
    StartField := 1
  else
    StartField := 0;

  for I := StartField to List.Count - 1 do
  begin
    if I > StartField then
      ABuilder.Append(Encoding.FieldDelimiter);
    List[I].AppendTo(ABuilder);
  end;
end;

function THL7Segment.DeepCopy: THL7Segment;
var
  B: TStringBuilder;
  Text: string;
begin
  B := TStringBuilder.Create;
  try
    AppendBody(B);
    Text := B.ToString;
  finally
    B.Free;
  end;
  Result := THL7Segment.Create(FName, Encoding);
  Result.Value := Text;
end;

procedure THL7Segment.AddEmptyField;
begin
  AddNewField('');
end;

procedure THL7Segment.AddNewField(const AContent: string; APosition: Integer);
var
  Field: THL7Field;
begin
  Field := THL7Field.Create(AContent, Encoding);
  try
    AddNewField(Field, APosition);
  except
    Field.Free; // not added, so we still own it
    raise;
  end;
end;

procedure THL7Segment.AddNewField(const AContent: string; AIsDelimiters: Boolean);
var
  Field: THL7Field;
begin
  Field := THL7Field.Create(AContent, Encoding, AIsDelimiters);
  AddNewField(Field, -1); // appending cannot fail
end;

function THL7Segment.AddNewField(AField: THL7Field; APosition: Integer): Boolean;
var
  List: TObjectList<THL7Field>;
  Index: Integer;
begin
  if APosition = 0 then
    raise EHL7Exception.Create(
      'Unable to add new field in segment ' + FName +
      ' Error - position must be 1 or more, or negative for the end');

  List := Fields;

  if APosition < 0 then
    List.Add(AField)
  else
  begin
    Index := APosition - 1; // list is 0-based
    if Index < List.Count then
    begin
      if List[Index] <> AField then
        List[Index] := AField; // the list frees the old one
    end
    else
    begin
      while List.Count < Index do
        List.Add(THL7Field.Create('', AField.Encoding));
      List.Add(AField);
    end;
  end;
  Result := True;
end;

function THL7Segment.FieldAt(APosition: Integer): THL7Field;
begin
  if APosition < 1 then
    raise EHL7Exception.Create(
      'Field not available Error - position must be 1 or more, got ' +
      IntToStr(APosition));

  if APosition > Fields.Count then
    Result := nil
  else
    Result := Fields[APosition - 1];
end;

function THL7Segment.TryGetField(APosition: Integer; out AField: THL7Field): Boolean;
begin
  AField := nil;
  Result := (APosition >= 1) and (APosition <= Fields.Count);
  if Result then
    AField := Fields[APosition - 1];
end;

procedure THL7Segment.SerializeSegment(ABuilder: TStringBuilder);
begin
  AppendBody(ABuilder);
  ABuilder.Append(Encoding.SegmentDelimiter);
end;

procedure THL7Segment.ParseAll;
var
  Field: THL7Field;
begin
  for Field in Fields do
    Field.ParseAll;
end;

end.
