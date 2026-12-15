{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Component;

{ Port of Component.cs: the text between two '^', split on '&' into
  sub-components.

  Differences from upstream, on purpose:
  - The list of sub-components is owned by the component and cannot be
    replaced from outside, so upstream's SubComponentList setter is not ported.
  - SubComponents(n) is named SubComponentAt(n), and the no-argument
    SubComponents() is the property SubComponents. Position is 1-based, as upstream.
  - No ReadOnlyMemory slices and no fast path in AppendTo (see HL7Bridge.Core.Element).
  - An out-of-range position raises EHL7Exception with our own text, because
    there is no inner .NET exception to quote. }

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Element,
  HL7Bridge.Core.SubComponent;

type
  THL7Component = class(THL7Element)
  private
    FSubComponents: TObjectList<THL7SubComponent>; // owns its items
    FIsSubComponentized: Boolean;
    FIsDelimiter: Boolean;
    function GetList: TObjectList<THL7SubComponent>;
    function GetSubComponents: TObjectList<THL7SubComponent>;
    function GetIsSubComponentized: Boolean;
    procedure SetIsSubComponentized(AValue: Boolean);
  protected
    procedure ProcessValue; override;
  public
    { An empty component, or a delimiter marker (AIsDelimiter): a marker keeps
      its whole value as one sub-component and is never split. }
    constructor Create(AEncoding: THL7Encoding; AIsDelimiter: Boolean = False); overload;
    { AValue is the raw text between two '^', still escaped. }
    constructor Create(const AValue: string; AEncoding: THL7Encoding); overload;
    destructor Destroy; override;

    { The sub-component at the 1-based position. Raises EHL7Exception if there is none. }
    function SubComponentAt(APosition: Integer): THL7SubComponent;
    function TryGetSubComponent(APosition: Integer; out ASubComponent: THL7SubComponent): Boolean;
    { Owned by this component: do not free the list or its items. }
    property SubComponents: TObjectList<THL7SubComponent> read GetSubComponents;
    { True when the text contained more than one sub-component. }
    property IsSubComponentized: Boolean read GetIsSubComponentized write SetIsSubComponentized;

    { Appends the escaped text, sub-components joined with AEncoding's '&'. }
    procedure AppendTo(ABuilder: TStringBuilder; AEncoding: THL7Encoding);
    { Builds every child now instead of on first use. }
    procedure ParseAll;
  end;

implementation

uses
  System.StrUtils;

constructor THL7Component.Create(AEncoding: THL7Encoding; AIsDelimiter: Boolean);
begin
  inherited Create(AEncoding);
  FIsDelimiter := AIsDelimiter;
end;

constructor THL7Component.Create(const AValue: string; AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
  Value := AValue;
end;

destructor THL7Component.Destroy;
begin
  FSubComponents.Free; // Free is safe on nil
  inherited;
end;

function THL7Component.GetList: TObjectList<THL7SubComponent>;
begin
  // No EnsureParsed here: ProcessValue itself needs the list.
  if FSubComponents = nil then
    FSubComponents := TObjectList<THL7SubComponent>.Create(True);
  Result := FSubComponents;
end;

function THL7Component.GetSubComponents: TObjectList<THL7SubComponent>;
begin
  EnsureParsed;
  Result := GetList;
end;

function THL7Component.GetIsSubComponentized: Boolean;
begin
  EnsureParsed;
  Result := FIsSubComponentized;
end;

procedure THL7Component.SetIsSubComponentized(AValue: Boolean);
begin
  EnsureParsed;
  FIsSubComponentized := AValue;
end;

procedure THL7Component.ProcessValue;
var
  List: TObjectList<THL7SubComponent>;
  Raw: string;
  Delim: Char;
  Start, Stop: Integer;
begin
  List := GetList;

  if FIsDelimiter then
  begin
    // Same as upstream: the decoded value becomes the single sub-component.
    List.Add(THL7SubComponent.Create(Value, Encoding));
    Exit;
  end;

  Raw := RawValue;
  Delim := Encoding.SubComponentDelimiter;
  List.Clear;

  Start := 1; // Delphi strings are 1-based
  repeat
    Stop := PosEx(Delim, Raw, Start);
    if Stop = 0 then
      List.Add(THL7SubComponent.Create(Copy(Raw, Start, MaxInt), Encoding))
    else
    begin
      List.Add(THL7SubComponent.Create(Copy(Raw, Start, Stop - Start), Encoding));
      Start := Stop + 1;
    end;
  until Stop = 0;

  FIsSubComponentized := List.Count > 1;
end;

function THL7Component.SubComponentAt(APosition: Integer): THL7SubComponent;
begin
  if not TryGetSubComponent(APosition, Result) then
    raise EHL7Exception.Create(
      'SubComponent not available Error-position ' + IntToStr(APosition) +
      ' is outside 1..' + IntToStr(SubComponents.Count));
end;

function THL7Component.TryGetSubComponent(APosition: Integer;
  out ASubComponent: THL7SubComponent): Boolean;
begin
  ASubComponent := nil;
  Result := (APosition >= 1) and (APosition <= SubComponents.Count);
  if Result then
    ASubComponent := SubComponents[APosition - 1]; // list is 0-based
end;

procedure THL7Component.AppendTo(ABuilder: TStringBuilder; AEncoding: THL7Encoding);
var
  Subs: TObjectList<THL7SubComponent>;
  I: Integer;
begin
  Subs := SubComponents;
  if Subs.Count > 0 then
    for I := 0 to Subs.Count - 1 do
    begin
      if I > 0 then
        ABuilder.Append(AEncoding.SubComponentDelimiter);
      ABuilder.Append(Subs[I].EncodedValue(AEncoding));
    end
  else
    ABuilder.Append(EncodedValue(AEncoding));
end;

procedure THL7Component.ParseAll;
begin
  EnsureParsed;
end;

end.
