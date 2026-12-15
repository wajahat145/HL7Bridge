{
  Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
  Original: https://github.com/Efferent-Health/HL7-V2
  Copyright (c) 2025 Efferent, Inc.
  This unit is a rewrite for learning purposes, not a copy.
}
unit HL7Bridge.Core.Exceptions;

{ Port of HL7Exception.cs.

  Differences from upstream, on purpose:
  - No inner exception parameter. Delphi has its own mechanism for wrapping
    exceptions (RaiseOuterException), and nothing in this project needs it yet.
  - One constructor with a default code instead of two overloads. Declaring a
    second constructor named Create would hide Exception.Create anyway, so a
    single one with a default value is the simplest thing that works. }

interface

uses
  System.SysUtils;

type
  EHL7Exception = class(Exception)
  public
    const
      RequiredFieldMissing = 'Validation Error - Required field missing in message';
      UnsupportedMessageType = 'Validation Error - Message Type not supported by this implementation';
      BadMessage = 'Validation Error - Bad Message';
      ParsingError = 'Parsing Error';
      SerializationError = 'Serialization Error';
  private
    FErrorCode: string;
  public
    constructor Create(const AMessage: string; const AErrorCode: string = '');
    { Same format as upstream: "<ErrorCode> : <Message>". }
    function ToString: string; override;
    property ErrorCode: string read FErrorCode write FErrorCode;
  end;

implementation

constructor EHL7Exception.Create(const AMessage: string; const AErrorCode: string);
begin
  inherited Create(AMessage);
  FErrorCode := AErrorCode;
end;

function EHL7Exception.ToString: string;
begin
  Result := FErrorCode + ' : ' + Message;
end;

end.
