{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Element;

{ Port of MessageElement.cs: the base of sub-component, component, field and
  segment. It holds the raw (still escaped) text, decodes it on read, and builds
  its children only when something asks for them.

  Differences from upstream, on purpose:
  - No ReadOnlyMemory slices. Upstream avoids copying the message text. This port
    keeps a plain string per element. Reading and writing Value behave the same.
  - A Delphi string cannot be nil, so "present but null" ("" in the message) is
    reported by IsNull, and Value returns '' for it. Upstream returns null.
    EncodedValue writes it back as "" so a message round-trips.
  - The element does NOT own the encoding. The message owns it and must outlive
    every element that points at it. }

interface

uses
  System.SysUtils,
  HL7Bridge.Core.Encoding;

type
  THL7Element = class abstract
  private
    FRaw: string;
    FUnparsed: Boolean;
    FEncoding: THL7Encoding; // not owned, see the unit comment
    function GetValue: string;
    procedure SetValue(const AValue: string);
    function GetIsNull: Boolean;
    function GetUndecodedValue: string;
  protected
    constructor Create(AEncoding: THL7Encoding);
    { Builds the children if the raw text changed since the last build. Every
      accessor that exposes children calls this first. }
    procedure EnsureParsed;
    { Splits the raw text into children. Called lazily by EnsureParsed. }
    procedure ProcessValue; virtual; abstract;
    property RawValue: string read FRaw;
    { True while the raw text has not been split yet. }
    property IsUnparsed: Boolean read FUnparsed;
  public
    { The text as HL7 escaped it, e.g. 'a\F\b'. Setting it stores the text as
      given and schedules the children to be rebuilt. }
    property UndecodedValue: string read GetUndecodedValue;
    { The text with escape sequences decoded, e.g. 'a|b'. '' when IsNull. }
    property Value: string read GetValue write SetValue;
    { True when the message said "" (present but null), different from empty. }
    property IsNull: Boolean read GetIsNull;
    property Encoding: THL7Encoding read FEncoding;

    { Marks the element as present but null. }
    procedure SetNull;
    { The text as written into a message with AEncoding: escaped, or "" for null. }
    function EncodedValue(AEncoding: THL7Encoding): string;
  end;

implementation

constructor THL7Element.Create(AEncoding: THL7Encoding);
begin
  inherited Create;
  FEncoding := AEncoding;
  FRaw := '';
  FUnparsed := False;
end;

function THL7Element.GetIsNull: Boolean;
begin
  Result := FRaw = FEncoding.PresentButNull;
end;

function THL7Element.GetUndecodedValue: string;
begin
  if IsNull then
    Result := ''
  else
    Result := FRaw;
end;

function THL7Element.GetValue: string;
begin
  if IsNull then
    Result := ''
  else
    Result := FEncoding.Decode(FRaw);
end;

procedure THL7Element.SetValue(const AValue: string);
begin
  FRaw := AValue;
  FUnparsed := True;
end;

procedure THL7Element.SetNull;
begin
  SetValue(FEncoding.PresentButNull);
end;

function THL7Element.EncodedValue(AEncoding: THL7Encoding): string;
begin
  if IsNull then
    Result := AEncoding.PresentButNull
  else
    Result := AEncoding.Encode(Value);
end;

procedure THL7Element.EnsureParsed;
begin
  if FUnparsed then
  begin
    FUnparsed := False;
    ProcessValue;
  end;
end;

end.
