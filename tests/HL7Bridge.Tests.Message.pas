unit HL7Bridge.Tests.Message;

{ Tests for THL7Message. REQ-01: an unchanged message writes back identically.
  REQ-02: PID.5 is stored exactly as received. REQ-03: a bad message raises
  EHL7Exception. REQ-04: escapes decode on read and encode on write.
  All sample text is invented. }

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  HL7Bridge.Core.Message;

type
  [TestFixture]
  TMessageTests = class
  private
    FMsg: THL7Message; // owned by the fixture, freed in TearDown
    function Load(const AText: string): THL7Message; // owned by the fixture
    procedure ExpectBadMessage(const AText: string);
    // True if AAction raises EHL7Exception (DUnitX WillRaise here takes no anonymous methods)
    function Raises(const AAction: TProc): Boolean;
  public
    [TearDown]
    procedure TearDown;

    { REQ-03: validation }
    [Test]
    // REQ-03
    procedure ParseMessage_EmptyText_RaisesEHL7Exception;
    [Test]
    // REQ-03
    procedure ParseMessage_NotStartingWithMsh_RaisesEHL7Exception;
    [Test]
    // REQ-03
    procedure ParseMessage_TooFewMshFields_RaisesEHL7Exception;
    [Test]
    // REQ-03
    procedure ParseMessage_NoMshTen_RaisesEHL7Exception;
    [Test]
    // REQ-03
    procedure ParseMessage_BadSegmentName_RaisesEHL7Exception;
    [Test]
    // REQ-03
    procedure ParseMessage_BadMessage_ErrorCodeIsBadMessage;

    { parsing }
    [Test]
    procedure ParseMessage_Sample_ReadsHeaderProperties;
    [Test]
    procedure ParseMessage_Sample_CountsSegments;
    [Test]
    procedure ParseMessage_Twice_DoesNotDoubleTheSegments;
    [Test]
    procedure ParseMessage_LfSeparated_IsAccepted;
    [Test]
    procedure ParseMessage_CrLfSeparated_IsAccepted;

    { reading values }
    [Test]
    procedure GetValue_MshOne_ReturnsFieldSeparator;
    [Test]
    procedure GetValue_MshTwo_ReturnsDelimiters;
    [Test]
    // REQ-03
    procedure GetValue_MshTen_ReturnsControlId;
    [Test]
    procedure GetValue_PidThree_ReturnsWholeIdentifier;
    [Test]
    procedure GetValue_PidThreeOne_ReturnsPatientId;
    [Test]
    // REQ-02
    procedure GetValue_PidFiveOne_ReturnsFamilyName;
    [Test]
    // REQ-02
    procedure GetValue_PidFive_ReturnsNameExactlyAsReceived;
    [Test]
    procedure GetValue_PidSeven_ReturnsBirthDate;
    [Test]
    procedure GetValue_EmptyField_ReturnsEmptyString;
    [Test]
    procedure GetValue_SecondRepetition_ReturnsIt;
    [Test]
    procedure GetValue_SecondSegmentOccurrence_ReturnsIt;
    [Test]
    procedure GetValue_SubComponent_ReturnsIt;
    [Test]
    // REQ-04
    procedure GetValue_EscapedField_DecodesOnce;
    [Test]
    procedure GetValue_MissingSegment_RaisesEHL7Exception;
    [Test]
    procedure GetValue_MissingField_RaisesEHL7Exception;
    [Test]
    procedure GetValue_MissingComponent_RaisesEHL7Exception;
    [Test]
    procedure GetValue_MalformedPath_RaisesEHL7Exception;
    [Test]
    procedure GetValue_FivePartPath_RaisesEHL7Exception;
    [Test]
    procedure GetValue_FieldZero_RaisesEHL7Exception;

    { shape questions }
    [Test]
    procedure IsComponentized_PidFive_IsTrue;
    [Test]
    procedure IsComponentized_PidSeven_IsFalse;
    [Test]
    procedure HasRepetitions_RepeatedField_IsTrue;
    [Test]
    procedure HasRepetitions_PlainField_IsFalse;
    [Test]
    procedure IsSubComponentized_WithAmpersand_IsTrue;

    { changing values }
    [Test]
    procedure SetValue_PidFiveOne_ChangesOnlyThatComponent;
    [Test]
    procedure SetValue_SecondOccurrence_ChangesOnlyThatSegment;
    [Test]
    procedure SetValue_NoOccurrence_ChangesEverySegmentOfThatName;
    [Test]
    procedure SetValue_MissingSegment_RaisesEHL7Exception;
    [Test]
    procedure SetValue_MalformedPath_RaisesEHL7Exception;

    { segments }
    [Test]
    procedure AddNewSegment_Built_IsWrittenAtTheEnd;
    [Test]
    procedure RemoveSegment_Existing_RemovesIt;
    [Test]
    procedure RemoveSegment_Missing_ReturnsFalse;
    [Test]
    procedure DefaultSegment_Missing_RaisesEHL7Exception;
    [Test]
    procedure SegmentsNamed_Unknown_ReturnsEmpty;

    { writing }
    [Test]
    // REQ-01
    procedure SerializeMessage_Unchanged_RoundTrips;
    [Test]
    // REQ-01
    procedure SerializeMessage_TrailingEmptyFields_RoundTrips;
    [Test]
    // REQ-01 REQ-04
    procedure SerializeMessage_EscapesAndRepetitions_RoundTrips;
    [Test]
    // REQ-01
    procedure ParseMessage_VerifyRoundTrip_ReturnsTrue;
    [Test]
    // REQ-01
    procedure SerializeMessage_AfterForceFullParse_RoundTrips;
    [Test]
    procedure SerializeMessage_AfterSetValue_ShowsTheChange;
    [Test]
    procedure IsSameAs_LfVersionOfTheSameMessage_IsTrue;
    [Test]
    procedure IsSameAs_DifferentMessage_IsFalse;
  end;

implementation

uses
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Segment;

const
  CR = #13;
  MshLine = 'MSH|^~\&|HL7BRIDGE|DEMO|API|DEMO|20261214101500||ADT^A01^ADT_A01|MSG00001|P|2.5';
  EvnLine = 'EVN|A01|20261214101500';
  PidLine = 'PID|1||10006579^^^DEMO^MR||Doe^Jane^Q||19800101|F|||1 Example St^^Berlin^^10115^DE';
  Pv1Line = 'PV1|1|I|WARD1^101^A';
  // The same four segments as samples/adt-a01.hl7
  Sample = MshLine + CR + EvnLine + CR + PidLine + CR + Pv1Line + CR;

function TMessageTests.Load(const AText: string): THL7Message;
begin
  FMsg.Free; // a previous message from this test, if any
  FMsg := THL7Message.Create(AText);
  FMsg.ParseMessage;
  Result := FMsg;
end;

procedure TMessageTests.ExpectBadMessage(const AText: string);
begin
  FMsg.Free;
  FMsg := THL7Message.Create(AText);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.ParseMessage;
    end));
end;

function TMessageTests.Raises(const AAction: TProc): Boolean;
begin
  Result := False;
  try
    AAction();
  except
    on EHL7Exception do
      Result := True;
  end;
end;

procedure TMessageTests.TearDown;
begin
  FreeAndNil(FMsg);
end;

{ ---- REQ-03 ---- }

procedure TMessageTests.ParseMessage_EmptyText_RaisesEHL7Exception;
begin
  ExpectBadMessage('');
end;

procedure TMessageTests.ParseMessage_NotStartingWithMsh_RaisesEHL7Exception;
begin
  ExpectBadMessage(PidLine + CR + MshLine + CR);
end;

procedure TMessageTests.ParseMessage_TooFewMshFields_RaisesEHL7Exception;
begin
  ExpectBadMessage('MSH|^~\&|HL7BRIDGE|DEMO|API|DEMO|20261214101500' + CR + PidLine + CR);
end;

procedure TMessageTests.ParseMessage_NoMshTen_RaisesEHL7Exception;
begin
  // MSH.10 is empty: "ADT^A01||P|2.5"
  ExpectBadMessage('MSH|^~\&|HL7BRIDGE|DEMO|API|DEMO|20261214101500||ADT^A01||P|2.5' + CR);
end;

procedure TMessageTests.ParseMessage_BadSegmentName_RaisesEHL7Exception;
begin
  ExpectBadMessage(MshLine + CR + 'pid|1||123' + CR);
end;

procedure TMessageTests.ParseMessage_BadMessage_ErrorCodeIsBadMessage;
var
  Code: string;
begin
  FMsg.Free;
  FMsg := THL7Message.Create(PidLine + CR + MshLine + CR);
  Code := '';
  try
    FMsg.ParseMessage;
  except
    on E: EHL7Exception do
      Code := E.ErrorCode;
  end;
  Assert.AreEqual(EHL7Exception.BadMessage, Code);
end;

{ ---- parsing ---- }

procedure TMessageTests.ParseMessage_Sample_ReadsHeaderProperties;
begin
  Load(Sample);
  Assert.AreEqual('2.5', FMsg.Version);
  Assert.AreEqual('ADT_A01', FMsg.MessageStructure);
  Assert.AreEqual('MSG00001', FMsg.MessageControlID);
  Assert.AreEqual('P', FMsg.ProcessingID);
end;

procedure TMessageTests.ParseMessage_Sample_CountsSegments;
begin
  Load(Sample);
  Assert.AreEqual(4, FMsg.SegmentCount);
  Assert.AreEqual(4, Integer(Length(FMsg.Segments)));
  Assert.AreEqual('MSH', FMsg.Segments[0].Name);
  Assert.AreEqual('PV1', FMsg.Segments[3].Name);
end;

procedure TMessageTests.ParseMessage_Twice_DoesNotDoubleTheSegments;
begin
  Load(Sample);
  FMsg.ParseMessage;
  Assert.AreEqual(4, FMsg.SegmentCount);
end;

procedure TMessageTests.ParseMessage_LfSeparated_IsAccepted;
begin
  Load(StringReplace(Sample, CR, #10, [rfReplaceAll]));
  Assert.AreEqual(4, FMsg.SegmentCount);
  Assert.AreEqual('MSG00001', FMsg.GetValue('MSH.10'));
end;

procedure TMessageTests.ParseMessage_CrLfSeparated_IsAccepted;
begin
  Load(StringReplace(Sample, CR, #13#10, [rfReplaceAll]));
  Assert.AreEqual(4, FMsg.SegmentCount);
  Assert.AreEqual('Doe', FMsg.GetValue('PID.5.1'));
end;

{ ---- reading values ---- }

procedure TMessageTests.GetValue_MshOne_ReturnsFieldSeparator;
begin
  Assert.AreEqual('|', Load(Sample).GetValue('MSH.1'));
end;

procedure TMessageTests.GetValue_MshTwo_ReturnsDelimiters;
begin
  Assert.AreEqual('^~\&', Load(Sample).GetValue('MSH.2'));
end;

procedure TMessageTests.GetValue_MshTen_ReturnsControlId;
begin
  Assert.AreEqual('MSG00001', Load(Sample).GetValue('MSH.10'));
end;

procedure TMessageTests.GetValue_PidThree_ReturnsWholeIdentifier;
begin
  Assert.AreEqual('10006579^^^DEMO^MR', Load(Sample).GetValue('PID.3'));
end;

procedure TMessageTests.GetValue_PidThreeOne_ReturnsPatientId;
begin
  Assert.AreEqual('10006579', Load(Sample).GetValue('PID.3.1'));
end;

procedure TMessageTests.GetValue_PidFiveOne_ReturnsFamilyName;
begin
  Assert.AreEqual('Doe', Load(Sample).GetValue('PID.5.1'));
  Assert.AreEqual('Jane', FMsg.GetValue('PID.5.2'));
end;

procedure TMessageTests.GetValue_PidFive_ReturnsNameExactlyAsReceived;
begin
  // Leading and trailing spaces and mixed case must survive: no trim, no case change
  Assert.AreEqual(' dOe ^Jane', Load('MSH|^~\&|A|B|C|D|20261214||ADT^A01|C1|P|2.5' + CR +
    'PID|1||1||' + ' dOe ^Jane' + CR).GetValue('PID.5'));
  Assert.AreEqual(' dOe ', FMsg.GetValue('PID.5.1'));
end;

procedure TMessageTests.GetValue_PidSeven_ReturnsBirthDate;
begin
  Assert.AreEqual('19800101', Load(Sample).GetValue('PID.7'));
end;

procedure TMessageTests.GetValue_EmptyField_ReturnsEmptyString;
begin
  Assert.AreEqual('', Load(Sample).GetValue('PID.2'));
end;

procedure TMessageTests.GetValue_SecondRepetition_ReturnsIt;
begin
  Load(MshLine + CR + 'PID|1||111~222~333' + CR);
  Assert.AreEqual('111', FMsg.GetValue('PID.3'));
  Assert.AreEqual('222', FMsg.GetValue('PID.3(2)'));
  Assert.AreEqual('333', FMsg.GetValue('PID.3[3]'));
end;

procedure TMessageTests.GetValue_SecondSegmentOccurrence_ReturnsIt;
begin
  Load(MshLine + CR + 'OBX|1|ST|first' + CR + 'OBX|2|ST|second' + CR);
  Assert.AreEqual('first', FMsg.GetValue('OBX.3'));
  Assert.AreEqual('second', FMsg.GetValue('OBX(2).3'));
end;

procedure TMessageTests.GetValue_SubComponent_ReturnsIt;
begin
  Load(MshLine + CR + 'PID|1||1||Doe&Van^Jane' + CR);
  Assert.AreEqual('Doe', FMsg.GetValue('PID.5.1.1'));
  Assert.AreEqual('Van', FMsg.GetValue('PID.5.1.2'));
end;

procedure TMessageTests.GetValue_EscapedField_DecodesOnce;
begin
  // \F\ is the field separator; \E\ is the escape character
  Load(MshLine + CR + 'PID|1||1||Doe\F\Roe^a\E\F\E\b' + CR);
  Assert.AreEqual('Doe|Roe', FMsg.GetValue('PID.5.1'));
  // "\E\F\E\" decodes to the literal text \F\, not on to a pipe
  Assert.AreEqual('a\F\b', FMsg.GetValue('PID.5.2'));
end;

procedure TMessageTests.GetValue_MissingSegment_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('OBX.1');
    end));
end;

procedure TMessageTests.GetValue_MissingField_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('PID.99');
    end));
end;

procedure TMessageTests.GetValue_MissingComponent_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('PID.7.9');
    end));
end;

procedure TMessageTests.GetValue_MalformedPath_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('PID');
    end));
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('pid.5');
    end));
end;

procedure TMessageTests.GetValue_FivePartPath_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('PID.5.1.1.1');
    end));
end;

procedure TMessageTests.GetValue_FieldZero_RaisesEHL7Exception;
begin
  // Paths are 1-based: MSH.0 and PID.0 do not exist
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.GetValue('PID.0');
    end));
end;

{ ---- shape questions ---- }

procedure TMessageTests.IsComponentized_PidFive_IsTrue;
begin
  Assert.IsTrue(Load(Sample).IsComponentized('PID.5'));
end;

procedure TMessageTests.IsComponentized_PidSeven_IsFalse;
begin
  Assert.IsFalse(Load(Sample).IsComponentized('PID.7'));
end;

procedure TMessageTests.HasRepetitions_RepeatedField_IsTrue;
begin
  Load(MshLine + CR + 'PID|1||111~222' + CR);
  Assert.IsTrue(FMsg.HasRepetitions('PID.3'));
end;

procedure TMessageTests.HasRepetitions_PlainField_IsFalse;
begin
  Assert.IsFalse(Load(Sample).HasRepetitions('PID.7'));
end;

procedure TMessageTests.IsSubComponentized_WithAmpersand_IsTrue;
begin
  Load(MshLine + CR + 'PID|1||1||Doe&Van^Jane' + CR);
  Assert.IsTrue(FMsg.IsSubComponentized('PID.5.1'));
  Assert.IsFalse(FMsg.IsSubComponentized('PID.5.2'));
end;

{ ---- changing values ---- }

procedure TMessageTests.SetValue_PidFiveOne_ChangesOnlyThatComponent;
begin
  Load(Sample);
  Assert.IsTrue(FMsg.SetValue('PID.5.1', 'Roe'));
  Assert.AreEqual('Roe', FMsg.GetValue('PID.5.1'));
  Assert.AreEqual('Jane', FMsg.GetValue('PID.5.2'));
  // The field keeps its raw text; what is written out reflects the edit
  Assert.IsTrue(Pos('|Roe^Jane^Q|', FMsg.SerializeMessage) > 0);
end;

procedure TMessageTests.SetValue_SecondOccurrence_ChangesOnlyThatSegment;
begin
  Load(MshLine + CR + 'OBX|1|ST|first' + CR + 'OBX|2|ST|second' + CR);
  FMsg.SetValue('OBX(2).3', 'changed');
  Assert.AreEqual('first', FMsg.GetValue('OBX.3'));
  Assert.AreEqual('changed', FMsg.GetValue('OBX(2).3'));
end;

procedure TMessageTests.SetValue_NoOccurrence_ChangesEverySegmentOfThatName;
begin
  Load(MshLine + CR + 'OBX|1|ST|first' + CR + 'OBX|2|ST|second' + CR);
  FMsg.SetValue('OBX.3', 'same');
  Assert.AreEqual('same', FMsg.GetValue('OBX.3'));
  Assert.AreEqual('same', FMsg.GetValue('OBX(2).3'));
end;

procedure TMessageTests.SetValue_MissingSegment_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.SetValue('OBX.3', 'x');
    end));
end;

procedure TMessageTests.SetValue_MalformedPath_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.SetValue('PID.5.1.1.1', 'x');
    end));
end;

{ ---- segments ---- }

procedure TMessageTests.AddNewSegment_Built_IsWrittenAtTheEnd;
var
  Seg: THL7Segment;
begin
  Load(Sample);
  Seg := THL7Segment.Create('ZXX', FMsg.Encoding);
  Seg.Value := 'ZXX|1|demo';
  FMsg.AddNewSegment(Seg); // the message owns Seg from here: no Free
  Assert.AreEqual(5, FMsg.SegmentCount);
  Assert.AreEqual(Sample + 'ZXX|1|demo' + CR, FMsg.SerializeMessage);
end;

procedure TMessageTests.RemoveSegment_Existing_RemovesIt;
begin
  Load(Sample);
  Assert.IsTrue(FMsg.RemoveSegment('EVN'));
  Assert.AreEqual(3, FMsg.SegmentCount);
  Assert.AreEqual(MshLine + CR + PidLine + CR + Pv1Line + CR, FMsg.SerializeMessage);
end;

procedure TMessageTests.RemoveSegment_Missing_ReturnsFalse;
begin
  Load(Sample);
  Assert.IsFalse(FMsg.RemoveSegment('OBX'));
  Assert.IsFalse(FMsg.RemoveSegment('PID', 5));
  Assert.AreEqual(4, FMsg.SegmentCount);
end;

procedure TMessageTests.DefaultSegment_Missing_RaisesEHL7Exception;
begin
  Load(Sample);
  Assert.IsTrue(Raises(
    procedure
    begin
      FMsg.DefaultSegment('OBX');
    end));
end;

procedure TMessageTests.SegmentsNamed_Unknown_ReturnsEmpty;
begin
  Assert.AreEqual(0, Integer(Length(Load(Sample).SegmentsNamed('OBX'))));
  Assert.AreEqual(1, Integer(Length(FMsg.SegmentsNamed('PID'))));
end;

{ ---- writing ---- }

procedure TMessageTests.SerializeMessage_Unchanged_RoundTrips;
begin
  Assert.AreEqual(Sample, Load(Sample).SerializeMessage);
end;

procedure TMessageTests.SerializeMessage_TrailingEmptyFields_RoundTrips;
const
  Text = MshLine + CR + 'PID|1||123|||||' + CR + 'PV1|1||||' + CR;
begin
  Assert.AreEqual(Text, Load(Text).SerializeMessage);
end;

procedure TMessageTests.SerializeMessage_EscapesAndRepetitions_RoundTrips;
const
  Text = MshLine + CR + 'PID|1||111~222||Doe\F\Roe^a\S\b\T\c\R\d\E\e&x||""' + CR;
begin
  Assert.AreEqual(Text, Load(Text).SerializeMessage);
end;

procedure TMessageTests.ParseMessage_VerifyRoundTrip_ReturnsTrue;
begin
  FMsg.Free;
  FMsg := THL7Message.Create(Sample);
  Assert.IsTrue(FMsg.ParseMessage(False, True));
end;

procedure TMessageTests.SerializeMessage_AfterForceFullParse_RoundTrips;
begin
  Load(Sample).ForceFullParse;
  Assert.AreEqual(Sample, FMsg.SerializeMessage);
end;

procedure TMessageTests.SerializeMessage_AfterSetValue_ShowsTheChange;
begin
  Load(Sample).SetValue('PID.5.1', 'Roe');
  Assert.AreEqual(StringReplace(Sample, 'Doe^Jane', 'Roe^Jane', []), FMsg.SerializeMessage);
end;

procedure TMessageTests.IsSameAs_LfVersionOfTheSameMessage_IsTrue;
begin
  Assert.IsTrue(Load(Sample).IsSameAs(StringReplace(Sample, CR, #10, [rfReplaceAll])));
end;

procedure TMessageTests.IsSameAs_DifferentMessage_IsFalse;
begin
  Assert.IsFalse(Load(Sample).IsSameAs(StringReplace(Sample, 'Doe', 'Roe', [])));
end;

initialization
  TDUnitX.RegisterTestFixture(TMessageTests);

end.
