{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.SubComponent;

{ Port of SubComponent.cs: the smallest piece of a message, the text between
  two '&'. It has no children. The slice constructor is not ported (see
  HL7Bridge.Core.Element). }

interface

uses
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Element;

type
  THL7SubComponent = class(THL7Element)
  protected
    procedure ProcessValue; override;
  public
    { AValue is the raw text as it appears in the message (still escaped). }
    constructor Create(const AValue: string; AEncoding: THL7Encoding);
  end;

implementation

constructor THL7SubComponent.Create(const AValue: string; AEncoding: THL7Encoding);
begin
  inherited Create(AEncoding);
  Value := AValue;
end;

procedure THL7SubComponent.ProcessValue;
begin
  // Nothing to split: a sub-component has no children.
end;

end.
