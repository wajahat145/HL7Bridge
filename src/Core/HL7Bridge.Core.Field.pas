{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Field;

{ Port of Field.cs and the helper ComponentCollection.cs: the text between two
  '|'. If it contains '~' it is a list of repetitions (each one a field again),
  otherwise it is split on '^' into components.

  Differences from upstream, on purpose:
  - ComponentCollection is not a class here. Its two jobs (position insert
    that pads with blank components, and a lookup that gives nil past the end)
    live in AddNewComponent and ComponentAt. The lists are TObjectList, so the
    field owns every component and repetition in them.
  - Ownership: AddNewComponent and AddRepeatingField take ownership of what you
    pass in, but only when they return normally. If they raise, you still own it.
  - Components(n) is ComponentAt(n), Repetitions(n) is RepetitionAt(n), and the
    no-argument versions are the properties Components and Repetitions.
    Repetitions is nil when the field has none, as upstream returns null.
  - ComponentAt keeps upstream's odd rule: past the end gives nil, but position
    below 1 raises EHL7Exception.
  - RepetitionAt past the end raises EHL7Exception. Upstream lets a .NET index
    error escape.
  - TryGetComponent returns False for position below 1. Upstream throws.
  - RemoveEmptyTrailingComponents is a procedure (upstream always returns True).
    A component that is present-but-null ("") is not empty and is kept.
  - Parsing clears both lists and resets IsComponentized first. Upstream leaves
    stale children from the previous value behind when a value changes shape.
  - Not ported: SerializeFieldAsync, the slice constructor, and the raw
    fast path in AppendTo (see HL7Bridge.Core.Element). Output is the same. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Element,
  HL7Bridge.Core.SubComponent,
  HL7Bridge.Core.Component;

type
  THL7Field = class(THL7Element)
  private
    FRepetitions: TObjectList<THL7Field>;   // owns its items
    FComponents: TObjectList<THL7Component>; // owns its items
    FIsComponentized: Boolean;
    FHasRepetitions: Boolean;
    FIsDelimitersField: Boolean;
    function GetComponentList: TObjectList<THL7Component>;
    function GetRepetitionList: TObjectList<THL7Field>;
    function GetComponents: TObjectList<THL7Component>;
    function GetRepetitions: TObjectList<THL7Field>;
    function GetIsComponentized: Boolean;
    procedure SetIsComponentized(AValue: Boolean);
    function GetHasRepetitions: Boolean;
    procedure SetHasRepetitions(AValue: Boolean);
    procedure AppendComponents(ABuilder: TStringBuilder);
  protected
    procedure ProcessValue; override;
  public
    { An empty field with no value yet. }
    constructor Create(AEncoding: THL7Encoding); overload;
    { AValue is the raw text between two '|', still escaped. }
    constructor Create(const AValue: string; AEncoding: THL7Encoding); overload;
    { AIsDelimitersField is for MSH.2 (the "^~\&" characters): the value is kept
      whole and never split. }
    constructor Create(const AValue: string; AEncoding: THL7Encoding;
      AIsDelimitersField: Boolean); overload;
    destructor Destroy; override;

    { Takes ownership of AComponent when it returns. Always True. }
    function AddNewComponent(AComponent: THL7Component): Boolean; overload;
    { Puts AComponent at the 1-based position. An existing component there is
      replaced (and freed). Past the end, blank components fill the gap.
      Raises EHL7Exception if APosition is below 1. }
    function AddNewComponent(AComponent: THL7Component; APosition: Integer): Boolean; overload;

    { The component at the 1-based position, nil past the end, EHL7Exception below 1. }
    function ComponentAt(APosition: Integer): THL7Component;
    function TryGetComponent(APosition: Integer; out AComponent: THL7Component): Boolean;
    { Owned by this field: do not free the list or its items. }
    property Components: TObjectList<THL7Component> read GetComponents;

    { nil if the field has no repetitions. Owned by this field. }
    property Repetitions: TObjectList<THL7Field> read GetRepetitions;
    { nil if the field has no repetitions; EHL7Exception if the number is out of range. }
    function RepetitionAt(ARepetitionNumber: Integer): THL7Field;
    function TryGetRepetition(ARepetitionNumber: Integer; out ARepetition: THL7Field): Boolean;
    { Raises EHL7Exception unless HasRepetitions. Takes ownership when it returns. }
    procedure AddRepeatingField(AField: THL7Field);

    { Removes components at the end whose text is empty. }
    procedure RemoveEmptyTrailingComponents;

    { Writes this field's components, not its repetitions. }
    procedure SerializeField(ABuilder: TStringBuilder);
    { Writes the field as a segment needs it: a delimiters field as it is,
      repetitions joined with '~', otherwise the components. }
    procedure AppendTo(ABuilder: TStringBuilder);
    { Builds every child now instead of on first use. }
    procedure ParseAll;

    property IsComponentized: Boolean read GetIsComponentized write SetIsComponentized;
    property HasRepetitions: Boolean read GetHasRepetitions write SetHasRepetitions;
    property IsDelimitersField: Boolean read FIsDelimitersField write FIsDelimitersField;
  end;

implementation

uses
  System.StrUtils;

{ Splits ARaw at every ADelimiter. '' gives one empty part. }
function SplitOn(const ARaw: string; ADelimiter: Char): TArray<string>;
var
  Parts: TList<string>;
  Start, Stop: Integer;
begin
  Parts := TList<string>.Create;
  try
    Start := 1; // Delphi strings are 1-based
    repeat
      Stop := PosEx(ADelimiter, ARaw, Start);
      if Stop = 0 then
        Parts.Add(Copy(ARaw, Start, MaxInt))
      else
      begin
        Parts.Add(Copy(ARaw, Start, Stop - Start));
        Start := Stop + 1;
      end;
    until Stop = 0;
    Result := Parts.ToArray;
  finally
    Parts.Free;
  end;
end;

constructor THL7Field.Create(AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
end;

constructor THL7Field.Create(const AValue: string; AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
  Value := AValue;
end;

constructor THL7Field.Create(const AValue: string; AEncoding: THL7Encoding;
  AIsDelimitersField: Boolean);
begin
  inherited Create(AEncoding);
  FIsDelimitersField := AIsDelimitersField;
  Value := AValue;
end;

destructor THL7Field.Destroy;
begin
  FRepetitions.Free; // Free is safe on nil
  FComponents.Free;
  inherited;
end;

function THL7Field.GetComponentList: TObjectList<THL7Component>;
begin
  // No EnsureParsed: ProcessValue itself needs the list.
  if FComponents = nil then
    FComponents := TObjectList<THL7Component>.Create(True);
  Result := FComponents;
end;

function THL7Field.GetRepetitionList: TObjectList<THL7Field>;
begin
  if FRepetitions = nil then
    FRepetitions := TObjectList<THL7Field>.Create(True);
  Result := FRepetitions;
end;

function THL7Field.GetComponents: TObjectList<THL7Component>;
begin
  EnsureParsed;
  Result := GetComponentList;
end;

function THL7Field.GetRepetitions: TObjectList<THL7Field>;
begin
  if HasRepetitions then
    Result := GetRepetitionList
  else
    Result := nil;
end;

function THL7Field.GetIsComponentized: Boolean;
begin
  EnsureParsed;
  Result := FIsComponentized;
end;

procedure THL7Field.SetIsComponentized(AValue: Boolean);
begin
  EnsureParsed;
  FIsComponentized := AValue;
end;

function THL7Field.GetHasRepetitions: Boolean;
begin
  EnsureParsed;
  Result := FHasRepetitions;
end;

procedure THL7Field.SetHasRepetitions(AValue: Boolean);
begin
  EnsureParsed;
  FHasRepetitions := AValue;
end;

procedure THL7Field.ProcessValue;
var
  Comps: TObjectList<THL7Component>;
  Reps: TObjectList<THL7Field>;
  Delimiters: THL7Component;
  Part: string;
begin
  Comps := GetComponentList;

  if FIsDelimitersField then
  begin
    // MSH.2: keep the whole text as one sub-component of a delimiter component.
    Comps.Clear;
    Delimiters := THL7Component.Create(Encoding, True);
    Comps.Add(Delimiters); // the list owns it from here
    Delimiters.SubComponents.Add(THL7SubComponent.Create(RawValue, Encoding));
    Exit;
  end;

  Reps := GetRepetitionList;
  Comps.Clear;
  Reps.Clear;
  FIsComponentized := False;
  FHasRepetitions := Pos(Encoding.RepeatDelimiter, RawValue) > 0;

  if FHasRepetitions then
  begin
    for Part in SplitOn(RawValue, Encoding.RepeatDelimiter) do
      Reps.Add(THL7Field.Create(Part, Encoding));
  end
  else
  begin
    for Part in SplitOn(RawValue, Encoding.ComponentDelimiter) do
      Comps.Add(THL7Component.Create(Part, Encoding));
    FIsComponentized := Comps.Count > 1;
  end;
end;

function THL7Field.AddNewComponent(AComponent: THL7Component): Boolean;
begin
  Components.Add(AComponent);
  Result := True;
end;

function THL7Field.AddNewComponent(AComponent: THL7Component; APosition: Integer): Boolean;
var
  Comps: TObjectList<THL7Component>;
  Blank: THL7Component;
  Index: Integer;
begin
  if APosition < 1 then
    raise EHL7Exception.Create(
      'Unable to add new component Error - position must be 1 or more, got ' +
      IntToStr(APosition));

  Comps := Components;
  Index := APosition - 1; // list is 0-based

  if Index < Comps.Count then
  begin
    if Comps[Index] <> AComponent then
      Comps[Index] := AComponent; // the list frees the old one
  end
  else
  begin
    while Comps.Count < Index do
    begin
      Blank := THL7Component.Create(AComponent.Encoding);
      Comps.Add(Blank);
      Blank.Value := '';
    end;
    Comps.Add(AComponent);
  end;
  Result := True;
end;

function THL7Field.ComponentAt(APosition: Integer): THL7Component;
begin
  if APosition < 1 then
    raise EHL7Exception.Create(
      'Component not available Error - position must be 1 or more, got ' +
      IntToStr(APosition));

  if APosition > Components.Count then
    Result := nil
  else
    Result := Components[APosition - 1];
end;

function THL7Field.TryGetComponent(APosition: Integer;
  out AComponent: THL7Component): Boolean;
begin
  AComponent := nil;
  Result := (APosition >= 1) and (APosition <= Components.Count);
  if Result then
    AComponent := Components[APosition - 1];
end;

function THL7Field.RepetitionAt(ARepetitionNumber: Integer): THL7Field;
begin
  if not HasRepetitions then
    Exit(nil);

  if not TryGetRepetition(ARepetitionNumber, Result) then
    raise EHL7Exception.Create(
      'Repetition not available Error - ' + IntToStr(ARepetitionNumber) +
      ' is outside 1..' + IntToStr(GetRepetitionList.Count));
end;

function THL7Field.TryGetRepetition(ARepetitionNumber: Integer;
  out ARepetition: THL7Field): Boolean;
begin
  ARepetition := nil;
  Result := HasRepetitions and (ARepetitionNumber >= 1) and
    (ARepetitionNumber <= GetRepetitionList.Count);
  if Result then
    ARepetition := GetRepetitionList[ARepetitionNumber - 1];
end;

procedure THL7Field.AddRepeatingField(AField: THL7Field);
begin
  if not HasRepetitions then
    raise EHL7Exception.Create('Repeating field must have repetitions (HasRepetitions = true)');
  GetRepetitionList.Add(AField);
end;

procedure THL7Field.RemoveEmptyTrailingComponents;
var
  Comps: TObjectList<THL7Component>;
  I: Integer;
begin
  Comps := Components;
  for I := Comps.Count - 1 downto 0 do
  begin
    // A present-but-null component ("") is a value, not empty: keep it and stop.
    if Comps[I].IsNull or (Comps[I].Value <> '') then
      Break;
    Comps.Delete(I); // frees it
  end;
end;

procedure THL7Field.AppendComponents(ABuilder: TStringBuilder);
var
  Comps: TObjectList<THL7Component>;
  I: Integer;
begin
  Comps := Components;
  if Comps.Count > 0 then
    for I := 0 to Comps.Count - 1 do
    begin
      Comps[I].AppendTo(ABuilder, Encoding);
      if I < Comps.Count - 1 then
        ABuilder.Append(Encoding.ComponentDelimiter);
    end
  else
    ABuilder.Append(EncodedValue(Encoding));
end;

procedure THL7Field.SerializeField(ABuilder: TStringBuilder);
begin
  AppendComponents(ABuilder);
end;

procedure THL7Field.AppendTo(ABuilder: TStringBuilder);
var
  Reps: TObjectList<THL7Field>;
  J: Integer;
begin
  if FIsDelimitersField then
  begin
    ABuilder.Append(UndecodedValue);
    Exit;
  end;

  if HasRepetitions then
  begin
    Reps := GetRepetitionList;
    for J := 0 to Reps.Count - 1 do
    begin
      if J > 0 then
        ABuilder.Append(Encoding.RepeatDelimiter);
      Reps[J].AppendComponents(ABuilder);
    end;
  end
  else
    AppendComponents(ABuilder);
end;

procedure THL7Field.ParseAll;
var
  Component: THL7Component;
  Repetition: THL7Field;
begin
  for Component in Components do
    Component.ParseAll;

  if HasRepetitions then
    for Repetition in GetRepetitionList do
      Repetition.ParseAll;
end;

end.
