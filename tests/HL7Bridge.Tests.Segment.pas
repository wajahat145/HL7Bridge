unit HL7Bridge.Tests.Segment;

{ Tests for THL7Segment. REQ-01: a message reads back as it was written.
  REQ-02: PID.5 is stored exactly as received. }

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Segment;

type
  [TestFixture]
  TSegmentTests = class
  private
    FEncoding: THL7Encoding;
    function Serialized(ASegment: THL7Segment): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    { parsing }
    [Test]
    procedure Create_Pid_SplitsIntoFieldsAfterTheName;
    [Test]
    // REQ-02
    procedure Create_Pid_FieldFiveIsThePatientName;
    [Test]
    procedure Create_NameOnly_HasNoFields;
    [Test]
    procedure Create_TrailingDelimiter_HasEmptyLastField;
    [Test]
    procedure Create_Msh_FieldOneIsTheSeparator;
    [Test]
    procedure Create_Msh_FieldTwoIsTheDelimitersAndIsNotSplit;
    [Test]
    procedure Create_Msh_FieldTenIsTheControlId;
    [Test]
    procedure Create_Msh_HasTwelveFields;
    [Test]
    // REQ-04
    procedure Create_EscapedField_ValueDecodes;
    [Test]
    procedure SetValue_Twice_DoesNotDuplicateFields;
    [Test]
    procedure Name_CanBeChanged;
    [Test]
    procedure SequenceNo_DefaultsToZeroAndCanBeSet;

    { access }
    [Test]
    procedure FieldAt_PastEnd_ReturnsNil;
    [Test]
    procedure FieldAt_BelowOne_RaisesEHL7Exception;
    [Test]
    procedure TryGetField_InAndOutOfRange;

    { changing }
    [Test]
    procedure AddNewField_AtEnd_AppendsIt;
    [Test]
    procedure AddNewField_AtExistingPosition_ReplacesIt;
    [Test]
    procedure AddNewField_PastEnd_PadsWithBlankFields;
    [Test]
    procedure AddNewField_PositionZero_RaisesAndDoesNotLeak;
    [Test]
    procedure AddNewField_AsDelimiters_IsMarkedAndKeptWhole;
    [Test]
    procedure AddEmptyField_AddsAnEmptyField;

    { writing }
    [Test]
    // REQ-01
    procedure Serialize_Pid_RoundTrips;
    [Test]
    // REQ-01
    procedure Serialize_Msh_RoundTrips;
    [Test]
    // REQ-01 REQ-04
    procedure Serialize_EscapesRepetitionsAndNull_RoundTrips;
    [Test]
    procedure Serialize_BuiltFromCode_WritesNameFieldsAndDelimiter;
    [Test]
    procedure Serialize_NoFields_WritesOnlyTheName;
    [Test]
    procedure Serialize_UsesTheEncodingsSegmentDelimiter;
    [Test]
    procedure DeepCopy_IsIndependentOfTheOriginal;
    [Test]
    procedure DeepCopy_KeepsEscapesAndLaterEdits;
    [Test]
    procedure ParseAll_BuildsChildrenWithoutChangingText;
  end;

implementation

uses
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Field;

const
  PidText = 'PID|1||123^^^MRN||Smith^John^A||19800101|M';
  MshText = 'MSH|^~\&|APP|FAC|||20260101||ADT^A01|C1|P|2.5';

procedure TSegmentTests.Setup;
begin
  FEncoding := THL7Encoding.Create;
end;

procedure TSegmentTests.TearDown;
begin
  FreeAndNil(FEncoding);
end;

function TSegmentTests.Serialized(ASegment: THL7Segment): string;
var
  B: TStringBuilder;
begin
  B := TStringBuilder.Create;
  try
    ASegment.SerializeSegment(B);
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

{ parsing }

procedure TSegmentTests.Create_Pid_SplitsIntoFieldsAfterTheName;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := PidText;
    Assert.AreEqual(8, Integer(S.Fields.Count));
    Assert.AreEqual('1', S.FieldAt(1).Value);
    Assert.AreEqual('', S.FieldAt(2).Value);
    Assert.AreEqual(4, Integer(S.FieldAt(3).Components.Count));
    Assert.AreEqual('M', S.FieldAt(8).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_Pid_FieldFiveIsThePatientName;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := PidText;
    Assert.AreEqual('Smith^John^A', S.FieldAt(5).Value);
    Assert.AreEqual('Smith', S.FieldAt(5).ComponentAt(1).Value);
    Assert.AreEqual('John', S.FieldAt(5).ComponentAt(2).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_NameOnly_HasNoFields;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID';
    Assert.AreEqual(0, Integer(S.Fields.Count));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_TrailingDelimiter_HasEmptyLastField;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|';
    Assert.AreEqual(2, Integer(S.Fields.Count));
    Assert.AreEqual('', S.FieldAt(2).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_Msh_FieldOneIsTheSeparator;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  try
    S.Value := MshText;
    Assert.AreEqual('|', S.FieldAt(1).UndecodedValue);
    Assert.IsTrue(S.FieldAt(1).IsDelimitersField);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_Msh_FieldTwoIsTheDelimitersAndIsNotSplit;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  try
    S.Value := MshText;
    Assert.IsTrue(S.FieldAt(2).IsDelimitersField);
    Assert.AreEqual('^~\&', S.FieldAt(2).UndecodedValue);
    Assert.IsFalse(S.FieldAt(2).HasRepetitions);
    Assert.AreEqual(1, Integer(S.FieldAt(2).Components.Count));
    Assert.AreEqual('APP', S.FieldAt(3).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_Msh_FieldTenIsTheControlId;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  try
    S.Value := MshText;
    Assert.AreEqual('C1', S.FieldAt(10).Value);
    Assert.AreEqual('ADT', S.FieldAt(9).ComponentAt(1).Value);
    Assert.AreEqual('2.5', S.FieldAt(12).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_Msh_HasTwelveFields;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  try
    S.Value := MshText;
    Assert.AreEqual(12, Integer(S.Fields.Count));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Create_EscapedField_ValueDecodes;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a\F\b';
    Assert.AreEqual('a|b', S.FieldAt(1).Value);
    Assert.AreEqual('a\F\b', S.FieldAt(1).UndecodedValue);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.SetValue_Twice_DoesNotDuplicateFields;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b';
    Assert.AreEqual(2, Integer(S.Fields.Count));
    S.Value := 'PID|x';
    Assert.AreEqual(1, Integer(S.Fields.Count));
    Assert.AreEqual('x', S.FieldAt(1).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Name_CanBeChanged;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    Assert.AreEqual('PID', S.Name);
    S.Name := 'PV1';
    Assert.AreEqual('PV1', S.Name);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.SequenceNo_DefaultsToZeroAndCanBeSet;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    Assert.AreEqual(0, S.SequenceNo);
    S.SequenceNo := 3;
    Assert.AreEqual(3, S.SequenceNo);
  finally
    S.Free;
  end;
end;

{ access }

procedure TSegmentTests.FieldAt_PastEnd_ReturnsNil;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b';
    Assert.IsNull(S.FieldAt(3));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.FieldAt_BelowOne_RaisesEHL7Exception;
var
  S: THL7Segment;
  Raised: Boolean;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b';
    Raised := False;
    try
      S.FieldAt(0);
    except
      on EHL7Exception do
        Raised := True;
    end;
    Assert.IsTrue(Raised);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.TryGetField_InAndOutOfRange;
var
  S: THL7Segment;
  F: THL7Field;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b';
    Assert.IsTrue(S.TryGetField(2, F));
    Assert.AreEqual('b', F.Value);
    Assert.IsFalse(S.TryGetField(3, F));
    Assert.IsNull(F);
    Assert.IsFalse(S.TryGetField(0, F));
  finally
    S.Free;
  end;
end;

{ changing }

procedure TSegmentTests.AddNewField_AtEnd_AppendsIt;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b';
    S.AddNewField('c');
    Assert.AreEqual(3, Integer(S.Fields.Count));
    Assert.AreEqual('c', S.FieldAt(3).Value);
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.AddNewField_AtExistingPosition_ReplacesIt;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a|b|c';
    S.AddNewField('X', 2);
    Assert.AreEqual(3, Integer(S.Fields.Count));
    Assert.AreEqual('PID|a|X|c' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.AddNewField_PastEnd_PadsWithBlankFields;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a';
    S.AddNewField('e', 4);
    Assert.AreEqual(4, Integer(S.Fields.Count));
    Assert.AreEqual('PID|a|||e' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.AddNewField_PositionZero_RaisesAndDoesNotLeak;
var
  S: THL7Segment;
  Raised: Boolean;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a';
    Raised := False;
    try
      S.AddNewField('x', 0);
    except
      on EHL7Exception do
        Raised := True;
    end;
    Assert.IsTrue(Raised);
    Assert.AreEqual(1, Integer(S.Fields.Count));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.AddNewField_AsDelimiters_IsMarkedAndKeptWhole;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('XXX', FEncoding);
  try
    S.AddNewField('^~\&', True);
    Assert.IsTrue(S.FieldAt(1).IsDelimitersField);
    Assert.AreEqual('XXX|^~\&' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.AddEmptyField_AddsAnEmptyField;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.AddNewField('a');
    S.AddEmptyField;
    Assert.AreEqual(2, Integer(S.Fields.Count));
    Assert.AreEqual('PID|a|' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

{ writing }

procedure TSegmentTests.Serialize_Pid_RoundTrips;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := PidText;
    Assert.AreEqual(PidText + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Serialize_Msh_RoundTrips;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  try
    S.Value := MshText;
    Assert.AreEqual(MshText + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Serialize_EscapesRepetitionsAndNull_RoundTrips;
const
  Text = 'PID|""|a\F\b^c&d~e\T\f||x\S\y';
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := Text;
    Assert.AreEqual(Text + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Serialize_BuiltFromCode_WritesNameFieldsAndDelimiter;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.AddNewField('1');
    S.AddNewField('a|b'); // raw text with a field delimiter: must be escaped
    Assert.AreEqual('PID|1|a\F\b' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Serialize_NoFields_WritesOnlyTheName;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    Assert.AreEqual('PID' + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.Serialize_UsesTheEncodingsSegmentDelimiter;
var
  S: THL7Segment;
begin
  FEncoding.SegmentDelimiter := #10;
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := 'PID|a';
    Assert.AreEqual('PID|a' + #10, Serialized(S));
  finally
    S.Free;
  end;
end;

procedure TSegmentTests.DeepCopy_IsIndependentOfTheOriginal;
var
  S, Copy: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  Copy := nil;
  try
    S.Value := 'PID|a|b';
    Copy := S.DeepCopy;
    Assert.AreEqual('PID', Copy.Name);
    Assert.AreEqual('PID|a|b' + #13, Serialized(Copy));
    Copy.FieldAt(1).Value := 'z';
    Assert.AreEqual('a', S.FieldAt(1).Value);
    Assert.AreEqual('z', Copy.FieldAt(1).Value);
  finally
    Copy.Free;
    S.Free;
  end;
end;

procedure TSegmentTests.DeepCopy_KeepsEscapesAndLaterEdits;
var
  S, Copy: THL7Segment;
begin
  S := THL7Segment.Create('MSH', FEncoding);
  Copy := nil;
  try
    S.Value := MshText;
    S.FieldAt(3).Value := 'x\F\y';
    S.AddNewField('late');
    Copy := S.DeepCopy;
    Assert.AreEqual('MSH|^~\&|x\F\y|FAC|||20260101||ADT^A01|C1|P|2.5|late' + #13,
      Serialized(Copy));
  finally
    Copy.Free;
    S.Free;
  end;
end;

procedure TSegmentTests.ParseAll_BuildsChildrenWithoutChangingText;
var
  S: THL7Segment;
begin
  S := THL7Segment.Create('PID', FEncoding);
  try
    S.Value := PidText;
    S.ParseAll;
    Assert.AreEqual(PidText + #13, Serialized(S));
  finally
    S.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSegmentTests);

end.
