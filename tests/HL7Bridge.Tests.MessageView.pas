unit HL7Bridge.Tests.MessageView;

{ Tests for TMessageView: the values the form shows in its labels.
  REQ-02: PID.5 is read exactly as received. REQ-01: round trip flag.
  REQ-03: a bad message raises EHL7Exception. All sample text is invented. }

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  HL7Bridge.App.MessageView;

type
  [TestFixture]
  TMessageViewTests = class
  private
    FView: TMessageView; // owned by the fixture, freed in TearDown
    function Open(const AText: string): TMessageView; // owned by the fixture
  public
    [TearDown]
    procedure TearDown;

    [Test]
    procedure Summary_Sample_ReturnsControlIdAndType;
    [Test]
    // REQ-02
    procedure Summary_Sample_ReturnsPatientNameAndId;
    [Test]
    procedure Summary_Sample_ReturnsBirthDateAsReceived;
    [Test]
    // REQ-02
    procedure Summary_NameWithSpacesAndCase_IsNotChanged;
    [Test]
    procedure Summary_NoPidSegment_ReturnsEmptyPatientValues;
    [Test]
    procedure Lookup_PidFiveOne_ReturnsFamilyName;
    [Test]
    procedure Lookup_MissingSegment_RaisesEHL7Exception;
    [Test]
    // REQ-01
    procedure RoundTrips_UnchangedMessage_IsTrue;
    [Test]
    // REQ-03
    procedure Create_NotAMessage_RaisesEHL7Exception;
    [Test]
    procedure LoadMessageText_CrOnlyFile_PutsSegmentsOnSeparateLines;
  end;

implementation

uses
  System.IOUtils,
  HL7Bridge.Core.Exceptions;

const
  CR = #13;
  Sample =
    'MSH|^~\&|HL7BRIDGE|DEMO|API|DEMO|20261214101500||ADT^A01^ADT_A01|MSG00001|P|2.5' + CR +
    'EVN|A01|20261214101500' + CR +
    'PID|1||10006579^^^DEMO^MR||Doe^Jane^Q||19800101|F' + CR;

function TMessageViewTests.Open(const AText: string): TMessageView;
begin
  FView.Free; // a previous view from this test, if any
  FView := TMessageView.Create(AText);
  Result := FView;
end;

procedure TMessageViewTests.TearDown;
begin
  FreeAndNil(FView);
end;

procedure TMessageViewTests.Summary_Sample_ReturnsControlIdAndType;
begin
  Assert.AreEqual('MSG00001', Open(Sample).Summary.ControlId);
  Assert.AreEqual('ADT^A01^ADT_A01', FView.Summary.MessageType);
end;

procedure TMessageViewTests.Summary_Sample_ReturnsPatientNameAndId;
begin
  Assert.AreEqual('10006579', Open(Sample).Summary.PatientId);
  Assert.AreEqual('Doe', FView.Summary.FamilyName);
  Assert.AreEqual('Jane', FView.Summary.GivenName);
end;

procedure TMessageViewTests.Summary_Sample_ReturnsBirthDateAsReceived;
begin
  Assert.AreEqual('19800101', Open(Sample).Summary.BirthDate);
end;

procedure TMessageViewTests.Summary_NameWithSpacesAndCase_IsNotChanged;
begin
  Open('MSH|^~\&|A|B|C|D|20261214||ADT^A01|C1|P|2.5' + CR +
    'PID|1||1||' + ' dOe ^jANE' + CR);
  Assert.AreEqual(' dOe ', FView.Summary.FamilyName);
  Assert.AreEqual('jANE', FView.Summary.GivenName);
end;

procedure TMessageViewTests.Summary_NoPidSegment_ReturnsEmptyPatientValues;
begin
  Open('MSH|^~\&|A|B|C|D|20261214||ADT^A01|C1|P|2.5' + CR);
  Assert.AreEqual('C1', FView.Summary.ControlId);
  Assert.AreEqual('', FView.Summary.PatientId);
  Assert.AreEqual('', FView.Summary.FamilyName);
  Assert.AreEqual('', FView.Summary.BirthDate);
end;

procedure TMessageViewTests.Lookup_PidFiveOne_ReturnsFamilyName;
begin
  Assert.AreEqual('Doe', Open(Sample).Lookup('PID.5.1'));
end;

procedure TMessageViewTests.Lookup_MissingSegment_RaisesEHL7Exception;
var
  Raised: Boolean;
begin
  Open(Sample);
  Raised := False;
  try
    FView.Lookup('OBX.3');
  except
    on EHL7Exception do
      Raised := True;
  end;
  Assert.IsTrue(Raised);
end;

procedure TMessageViewTests.RoundTrips_UnchangedMessage_IsTrue;
begin
  Assert.IsTrue(Open(Sample).RoundTrips);
end;

procedure TMessageViewTests.Create_NotAMessage_RaisesEHL7Exception;
var
  Raised: Boolean;
  View: TMessageView;
begin
  Raised := False;
  View := nil;
  try
    View := TMessageView.Create('this is not HL7 at all, just some text');
  except
    on EHL7Exception do
      Raised := True;
  end;
  View.Free; // nil here; kept so a surprise success does not leak
  Assert.IsTrue(Raised);
end;

procedure TMessageViewTests.LoadMessageText_CrOnlyFile_PutsSegmentsOnSeparateLines;
var
  FileName, Text: string;
begin
  FileName := TPath.GetTempFileName;
  try
    TFile.WriteAllBytes(FileName, TEncoding.UTF8.GetBytes('MSH|a' + CR + 'PID|b' + CR));
    Text := LoadMessageText(FileName);
    Assert.AreEqual('MSH|a' + sLineBreak + 'PID|b' + sLineBreak, Text);
  finally
    TFile.Delete(FileName);
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TMessageViewTests);

end.
