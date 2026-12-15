unit HL7Bridge.Tests.Exceptions;

interface

uses
  DUnitX.TestFramework,
  HL7Bridge.Core.Exceptions;

type
  [TestFixture]
  TExceptionTests = class
  public
    [Test]
    procedure Create_WithMessageAndCode_StoresBoth;
    [Test]
    procedure Create_WithoutCode_ErrorCodeIsEmpty;
    [Test]
    procedure ToString_ReturnsCodeColonMessage;
    [Test]
    // REQ-03
    procedure Constants_BadMessage_HasUpstreamText;
    [Test]
    procedure Raise_WithCode_CanBeCaughtAsEHL7Exception;
  end;

implementation

uses
  System.SysUtils;

procedure TExceptionTests.Create_WithMessageAndCode_StoresBoth;
var
  E: EHL7Exception;
begin
  E := EHL7Exception.Create('boom', EHL7Exception.ParsingError); // freed below
  try
    Assert.AreEqual('boom', E.Message);
    Assert.AreEqual('Parsing Error', E.ErrorCode);
  finally
    E.Free;
  end;
end;

procedure TExceptionTests.Create_WithoutCode_ErrorCodeIsEmpty;
var
  E: EHL7Exception;
begin
  E := EHL7Exception.Create('boom'); // freed below
  try
    Assert.AreEqual('boom', E.Message);
    Assert.AreEqual('', E.ErrorCode);
  finally
    E.Free;
  end;
end;

procedure TExceptionTests.ToString_ReturnsCodeColonMessage;
var
  E: EHL7Exception;
begin
  E := EHL7Exception.Create('boom', EHL7Exception.SerializationError); // freed below
  try
    Assert.AreEqual('Serialization Error : boom', E.ToString);
  finally
    E.Free;
  end;
end;

procedure TExceptionTests.Constants_BadMessage_HasUpstreamText;
begin
  Assert.AreEqual('Validation Error - Bad Message', EHL7Exception.BadMessage);
end;

procedure TExceptionTests.Raise_WithCode_CanBeCaughtAsEHL7Exception;
var
  Code: string;
begin
  Code := '';
  try
    raise EHL7Exception.Create('boom', EHL7Exception.RequiredFieldMissing);
  except
    on E: EHL7Exception do
      Code := E.ErrorCode;
  end;
  Assert.AreEqual(EHL7Exception.RequiredFieldMissing, Code);
end;

initialization
  TDUnitX.RegisterTestFixture(TExceptionTests);

end.
