unit HL7Bridge.Tests.Field;

{ Tests for THL7Field. REQ-01: a message reads back as it was written.
  REQ-04: escapes decode on read and encode on write. }

interface

uses
  DUnitX.TestFramework,
  System.SysUtils,
  HL7Bridge.Core.Encoding,
  HL7Bridge.Core.Field;

type
  [TestFixture]
  TFieldTests = class
  private
    FEncoding: THL7Encoding;
    function Serialized(AField: THL7Field): string;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    { parsing }
    [Test]
    procedure Create_PlainText_HasOneComponent;
    [Test]
    procedure Create_WithCarets_SplitsIntoComponents;
    [Test]
    procedure Create_EmptyText_HasOneEmptyComponent;
    [Test]
    procedure Create_NoValue_HasNoComponents;
    [Test]
    procedure Create_WithTildes_SplitsIntoRepetitions;
    [Test]
    procedure Create_WithoutTildes_HasNoRepetitions;
    [Test]
    // REQ-04
    procedure Create_EscapedTilde_IsNotARepetition;
    [Test]
    // REQ-04
    procedure Value_DecodesTheWholeText;
    [Test]
    procedure Components_CanReachSubComponents;
    [Test]
    procedure SetValue_ChangingShape_RebuildsAndDropsStaleChildren;
    [Test]
    procedure Create_AsDelimitersField_KeepsTextWhole;

    { access }
    [Test]
    procedure ComponentAt_PastEnd_ReturnsNil;
    [Test]
    procedure ComponentAt_BelowOne_RaisesEHL7Exception;
    [Test]
    procedure TryGetComponent_InAndOutOfRange;
    [Test]
    procedure RepetitionAt_OutOfRange_RaisesEHL7Exception;
    [Test]
    procedure RepetitionAt_WithoutRepetitions_ReturnsNil;
    [Test]
    procedure TryGetRepetition_InAndOutOfRange;

    { changing }
    [Test]
    procedure AddNewComponent_AtEnd_AppendsIt;
    [Test]
    procedure AddNewComponent_AtExistingPosition_ReplacesIt;
    [Test]
    procedure AddNewComponent_PastEnd_FillsGapWithBlanks;
    [Test]
    procedure AddNewComponent_PositionBelowOne_RaisesEHL7Exception;
    [Test]
    procedure RemoveEmptyTrailingComponents_RemovesOnlyTheTrailingEmptyOnes;
    [Test]
    procedure RemoveEmptyTrailingComponents_KeepsPresentButNull;
    [Test]
    procedure AddRepeatingField_WithoutRepetitions_RaisesEHL7Exception;
    [Test]
    procedure AddRepeatingField_WithRepetitions_AddsIt;

    { writing }
    [Test]
    // REQ-01 REQ-04
    procedure AppendTo_Components_RoundTrips;
    [Test]
    // REQ-01
    procedure AppendTo_Repetitions_RoundTrips;
    [Test]
    // REQ-01 REQ-04
    procedure AppendTo_EscapesAndSubComponents_RoundTrips;
    [Test]
    // REQ-01
    procedure AppendTo_PresentButNull_KeepsQuotes;
    [Test]
    procedure AppendTo_DelimitersField_IsWrittenAsItIs;
    [Test]
    procedure AppendTo_NoValue_WritesNothing;
    [Test]
    // REQ-04
    procedure AppendTo_ComponentWithCaret_EscapesIt;
    [Test]
    procedure SerializeField_Components_MatchesAppendTo;
    [Test]
    procedure ParseAll_BuildsChildrenWithoutChangingText;
  end;

implementation

uses
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.Component;

procedure TFieldTests.Setup;
begin
  FEncoding := THL7Encoding.Create;
end;

procedure TFieldTests.TearDown;
begin
  FreeAndNil(FEncoding);
end;

function TFieldTests.Serialized(AField: THL7Field): string;
var
  B: TStringBuilder;
begin
  B := TStringBuilder.Create;
  try
    AField.AppendTo(B);
    Result := B.ToString;
  finally
    B.Free;
  end;
end;

{ parsing }

procedure TFieldTests.Create_PlainText_HasOneComponent;
var
  F: THL7Field;
begin
  F := THL7Field.Create('abc', FEncoding);
  try
    Assert.AreEqual(1, Integer(F.Components.Count));
    Assert.IsFalse(F.IsComponentized);
    Assert.IsFalse(F.HasRepetitions);
    Assert.AreEqual('abc', F.ComponentAt(1).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_WithCarets_SplitsIntoComponents;
var
  F: THL7Field;
begin
  F := THL7Field.Create('Smith^John^A', FEncoding);
  try
    Assert.AreEqual(3, Integer(F.Components.Count));
    Assert.IsTrue(F.IsComponentized);
    Assert.AreEqual('Smith', F.ComponentAt(1).Value);
    Assert.AreEqual('John', F.ComponentAt(2).Value);
    Assert.AreEqual('A', F.ComponentAt(3).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_EmptyText_HasOneEmptyComponent;
var
  F: THL7Field;
begin
  F := THL7Field.Create('', FEncoding);
  try
    Assert.AreEqual(1, Integer(F.Components.Count));
    Assert.AreEqual('', F.ComponentAt(1).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_NoValue_HasNoComponents;
var
  F: THL7Field;
begin
  F := THL7Field.Create(FEncoding);
  try
    Assert.AreEqual(0, Integer(F.Components.Count));
    Assert.IsFalse(F.HasRepetitions);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_WithTildes_SplitsIntoRepetitions;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a~b^c', FEncoding);
  try
    Assert.IsTrue(F.HasRepetitions);
    Assert.AreEqual(2, Integer(F.Repetitions.Count));
    Assert.AreEqual('a', F.RepetitionAt(1).Value);
    Assert.AreEqual(2, Integer(F.RepetitionAt(2).Components.Count));
    Assert.AreEqual('c', F.RepetitionAt(2).ComponentAt(2).Value);
    // The field itself holds repetitions, not components.
    Assert.AreEqual(0, Integer(F.Components.Count));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_WithoutTildes_HasNoRepetitions;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.IsFalse(F.HasRepetitions);
    Assert.IsNull(F.Repetitions);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_EscapedTilde_IsNotARepetition;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a\R\b', FEncoding);
  try
    Assert.IsFalse(F.HasRepetitions);
    Assert.AreEqual('a~b', F.ComponentAt(1).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Value_DecodesTheWholeText;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a\F\b^c', FEncoding);
  try
    Assert.AreEqual('a|b^c', F.Value);
    Assert.AreEqual('a|b', F.ComponentAt(1).Value);
    Assert.AreEqual('a\F\b^c', F.UndecodedValue);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Components_CanReachSubComponents;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a&b^c', FEncoding);
  try
    Assert.AreEqual(2, Integer(F.ComponentAt(1).SubComponents.Count));
    Assert.AreEqual('b', F.ComponentAt(1).SubComponentAt(2).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.SetValue_ChangingShape_RebuildsAndDropsStaleChildren;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.AreEqual(2, Integer(F.Components.Count));
    Assert.IsTrue(F.IsComponentized);

    F.Value := 'x~y';
    Assert.IsTrue(F.HasRepetitions);
    Assert.AreEqual(2, Integer(F.Repetitions.Count));
    Assert.AreEqual(0, Integer(F.Components.Count));
    Assert.IsFalse(F.IsComponentized);

    F.Value := 'z';
    Assert.IsFalse(F.HasRepetitions);
    Assert.AreEqual(1, Integer(F.Components.Count));
    Assert.AreEqual('z', F.ComponentAt(1).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.Create_AsDelimitersField_KeepsTextWhole;
var
  F: THL7Field;
begin
  F := THL7Field.Create('^~\&', FEncoding, True);
  try
    Assert.IsTrue(F.IsDelimitersField);
    Assert.IsFalse(F.HasRepetitions);
    Assert.AreEqual(1, Integer(F.Components.Count));
    Assert.AreEqual(1, Integer(F.ComponentAt(1).SubComponents.Count));
  finally
    F.Free;
  end;
end;

{ access }

procedure TFieldTests.ComponentAt_PastEnd_ReturnsNil;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.IsNull(F.ComponentAt(3));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.ComponentAt_BelowOne_RaisesEHL7Exception;
var
  F: THL7Field;
  Raised: Boolean;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Raised := False;
    try
      F.ComponentAt(0);
    except
      on EHL7Exception do
        Raised := True;
    end;
    Assert.IsTrue(Raised);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.TryGetComponent_InAndOutOfRange;
var
  F: THL7Field;
  C: THL7Component;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.IsTrue(F.TryGetComponent(2, C));
    Assert.AreEqual('b', C.Value);
    Assert.IsFalse(F.TryGetComponent(3, C));
    Assert.IsNull(C);
    Assert.IsFalse(F.TryGetComponent(0, C));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.RepetitionAt_OutOfRange_RaisesEHL7Exception;
var
  F: THL7Field;
  RaisedAtZero, RaisedPastEnd: Boolean;
begin
  F := THL7Field.Create('a~b', FEncoding);
  try
    RaisedAtZero := False;
    try
      F.RepetitionAt(0);
    except
      on EHL7Exception do
        RaisedAtZero := True;
    end;
    RaisedPastEnd := False;
    try
      F.RepetitionAt(3);
    except
      on EHL7Exception do
        RaisedPastEnd := True;
    end;
    Assert.IsTrue(RaisedAtZero, 'repetition 0');
    Assert.IsTrue(RaisedPastEnd, 'repetition 3');
  finally
    F.Free;
  end;
end;

procedure TFieldTests.RepetitionAt_WithoutRepetitions_ReturnsNil;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.IsNull(F.RepetitionAt(1));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.TryGetRepetition_InAndOutOfRange;
var
  F: THL7Field;
  R: THL7Field;
begin
  F := THL7Field.Create('a~b', FEncoding);
  try
    Assert.IsTrue(F.TryGetRepetition(2, R));
    Assert.AreEqual('b', R.Value);
    Assert.IsFalse(F.TryGetRepetition(3, R));
    Assert.IsNull(R);
  finally
    F.Free;
  end;
end;

{ changing }

procedure TFieldTests.AddNewComponent_AtEnd_AppendsIt;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b', FEncoding);
  try
    Assert.IsTrue(F.AddNewComponent(THL7Component.Create('c', FEncoding)));
    Assert.AreEqual(3, Integer(F.Components.Count));
    Assert.AreEqual('c', F.ComponentAt(3).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AddNewComponent_AtExistingPosition_ReplacesIt;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b^c', FEncoding);
  try
    F.AddNewComponent(THL7Component.Create('X', FEncoding), 2);
    Assert.AreEqual(3, Integer(F.Components.Count));
    Assert.AreEqual('a', F.ComponentAt(1).Value);
    Assert.AreEqual('X', F.ComponentAt(2).Value);
    Assert.AreEqual('c', F.ComponentAt(3).Value);
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AddNewComponent_PastEnd_FillsGapWithBlanks;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a', FEncoding);
  try
    F.AddNewComponent(THL7Component.Create('e', FEncoding), 4);
    Assert.AreEqual(4, Integer(F.Components.Count));
    Assert.AreEqual('', F.ComponentAt(2).Value);
    Assert.AreEqual('', F.ComponentAt(3).Value);
    Assert.AreEqual('e', F.ComponentAt(4).Value);
    Assert.AreEqual('a^^^e', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AddNewComponent_PositionBelowOne_RaisesEHL7Exception;
var
  F: THL7Field;
  C: THL7Component;
  Raised: Boolean;
begin
  F := THL7Field.Create('a', FEncoding);
  C := THL7Component.Create('x', FEncoding); // not added, so we still own it
  try
    Raised := False;
    try
      F.AddNewComponent(C, 0);
    except
      on EHL7Exception do
        Raised := True;
    end;
    Assert.IsTrue(Raised);
    Assert.AreEqual(1, Integer(F.Components.Count));
  finally
    C.Free;
    F.Free;
  end;
end;

procedure TFieldTests.RemoveEmptyTrailingComponents_RemovesOnlyTheTrailingEmptyOnes;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^^c^^', FEncoding);
  try
    F.RemoveEmptyTrailingComponents;
    Assert.AreEqual(3, Integer(F.Components.Count));
    Assert.AreEqual('a^^c', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.RemoveEmptyTrailingComponents_KeepsPresentButNull;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^""', FEncoding);
  try
    F.RemoveEmptyTrailingComponents;
    Assert.AreEqual(2, Integer(F.Components.Count));
    Assert.AreEqual('a^""', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AddRepeatingField_WithoutRepetitions_RaisesEHL7Exception;
var
  F, R: THL7Field;
  Raised: Boolean;
begin
  F := THL7Field.Create('a^b', FEncoding);
  R := THL7Field.Create('c', FEncoding); // not added, so we still own it
  try
    Raised := False;
    try
      F.AddRepeatingField(R);
    except
      on EHL7Exception do
        Raised := True;
    end;
    Assert.IsTrue(Raised);
  finally
    R.Free;
    F.Free;
  end;
end;

procedure TFieldTests.AddRepeatingField_WithRepetitions_AddsIt;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a~b', FEncoding);
  try
    F.AddRepeatingField(THL7Field.Create('c', FEncoding));
    Assert.AreEqual(3, Integer(F.Repetitions.Count));
    Assert.AreEqual('a~b~c', Serialized(F));
  finally
    F.Free;
  end;
end;

{ writing }

procedure TFieldTests.AppendTo_Components_RoundTrips;
var
  F: THL7Field;
begin
  F := THL7Field.Create('Smith^John^A\F\B', FEncoding);
  try
    Assert.AreEqual('Smith^John^A\F\B', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_Repetitions_RoundTrips;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a^b~c^d~e', FEncoding);
  try
    Assert.AreEqual('a^b~c^d~e', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_EscapesAndSubComponents_RoundTrips;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a\T\b&c^d\R\e~x&y\S\z', FEncoding);
  try
    Assert.AreEqual('a\T\b&c^d\R\e~x&y\S\z', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_PresentButNull_KeepsQuotes;
var
  F: THL7Field;
begin
  F := THL7Field.Create('""', FEncoding);
  try
    Assert.AreEqual('""', Serialized(F));
  finally
    F.Free;
  end;
  F := THL7Field.Create('a^""^c', FEncoding);
  try
    Assert.AreEqual('a^""^c', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_DelimitersField_IsWrittenAsItIs;
var
  F: THL7Field;
begin
  F := THL7Field.Create('^~\&', FEncoding, True);
  try
    Assert.AreEqual('^~\&', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_NoValue_WritesNothing;
var
  F: THL7Field;
begin
  F := THL7Field.Create(FEncoding);
  try
    Assert.AreEqual('', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.AppendTo_ComponentWithCaret_EscapesIt;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a', FEncoding);
  try
    // Raw text 'x^y' set from code: the caret is text, so it is written as \S\.
    F.AddNewComponent(THL7Component.Create('x^y', FEncoding));
    Assert.AreEqual('a^x\S\y', Serialized(F));
  finally
    F.Free;
  end;
end;

procedure TFieldTests.SerializeField_Components_MatchesAppendTo;
var
  F: THL7Field;
  B: TStringBuilder;
begin
  F := THL7Field.Create('a&b^c\F\d', FEncoding);
  B := TStringBuilder.Create;
  try
    F.SerializeField(B);
    Assert.AreEqual(Serialized(F), B.ToString);
    Assert.AreEqual('a&b^c\F\d', B.ToString);
  finally
    B.Free;
    F.Free;
  end;
end;

procedure TFieldTests.ParseAll_BuildsChildrenWithoutChangingText;
var
  F: THL7Field;
begin
  F := THL7Field.Create('a&b^c~d', FEncoding);
  try
    F.ParseAll;
    Assert.AreEqual('a&b^c~d', F.UndecodedValue);
    Assert.AreEqual('a&b^c~d', Serialized(F));
  finally
    F.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TFieldTests);

end.
