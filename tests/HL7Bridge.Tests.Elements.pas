unit HL7Bridge.Tests.Elements;

{ Tests for THL7SubComponent and THL7Component (and the THL7Element base).
  REQ-04: escapes decode on read and encode on write. }

interface

uses
  DUnitX.TestFramework,
  HL7Bridge.Core.Encoding;

type
  [TestFixture]
  TSubComponentTests = class
  private
    FEncoding: THL7Encoding;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    // REQ-04
    procedure Create_EscapedText_ValueDecodesAndUndecodedKeepsRaw;
    [Test]
    procedure Create_PresentButNull_IsNullAndValueIsEmpty;
    [Test]
    procedure Create_Empty_IsNotNull;
    [Test]
    procedure SetValue_ReplacesTheText;
    [Test]
    procedure SetNull_MakesItNull;
    [Test]
    // REQ-04
    procedure EncodedValue_EscapedText_RoundTrips;
    [Test]
    procedure EncodedValue_Null_GivesQuotes;
  end;

  [TestFixture]
  TComponentTests = class
  private
    FEncoding: THL7Encoding;
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    [Test]
    procedure Create_NoDelimiter_HasOneSubComponent;
    [Test]
    procedure Create_WithAmpersands_SplitsInOrder;
    [Test]
    procedure Create_EmptyText_HasOneEmptySubComponent;
    [Test]
    procedure Create_EmptyMiddlePart_IsKept;
    [Test]
    procedure Create_NoValue_HasNoSubComponents;
    [Test]
    procedure SubComponentAt_OutOfRange_RaisesEHL7Exception;
    [Test]
    procedure TryGetSubComponent_InAndOutOfRange;
    [Test]
    // REQ-04
    procedure Value_DecodesTheWholeText_PartsKeepTheirOwnEscapes;
    [Test]
    procedure SetValue_RebuildsTheSubComponents;
    [Test]
    procedure Create_PresentButNull_HasOneNullSubComponent;
    [Test]
    procedure Create_AsDelimiter_KeepsWholeValueAsOneSubComponent;
    [Test]
    procedure ParseAll_BuildsChildrenWithoutChangingText;
    [Test]
    // REQ-01 REQ-04
    procedure AppendTo_EscapedParts_RoundTrips;
    [Test]
    procedure AppendTo_NullPart_KeepsQuotes;
    [Test]
    procedure AppendTo_EmptyComponent_AppendsNothing;
    [Test]
    // REQ-04
    procedure AppendTo_PartWithDelimiterInText_EscapesIt;
  end;

implementation

uses
  System.SysUtils,
  HL7Bridge.Core.Exceptions,
  HL7Bridge.Core.SubComponent,
  HL7Bridge.Core.Component;

{ TSubComponentTests }

procedure TSubComponentTests.Setup;
begin
  FEncoding := THL7Encoding.Create;
end;

procedure TSubComponentTests.TearDown;
begin
  FreeAndNil(FEncoding);
end;

procedure TSubComponentTests.Create_EscapedText_ValueDecodesAndUndecodedKeepsRaw;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('a\F\b', FEncoding);
  try
    Assert.AreEqual('a|b', S.Value);
    Assert.AreEqual('a\F\b', S.UndecodedValue);
    Assert.IsFalse(S.IsNull);
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.Create_PresentButNull_IsNullAndValueIsEmpty;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('""', FEncoding);
  try
    Assert.IsTrue(S.IsNull);
    Assert.AreEqual('', S.Value);
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.Create_Empty_IsNotNull;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('', FEncoding);
  try
    Assert.IsFalse(S.IsNull);
    Assert.AreEqual('', S.Value);
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.SetValue_ReplacesTheText;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('old', FEncoding);
  try
    S.Value := 'new';
    Assert.AreEqual('new', S.Value);
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.SetNull_MakesItNull;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('x', FEncoding);
  try
    S.SetNull;
    Assert.IsTrue(S.IsNull);
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.EncodedValue_EscapedText_RoundTrips;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('a\F\b\T\c', FEncoding);
  try
    Assert.AreEqual('a\F\b\T\c', S.EncodedValue(FEncoding));
  finally
    S.Free;
  end;
end;

procedure TSubComponentTests.EncodedValue_Null_GivesQuotes;
var
  S: THL7SubComponent;
begin
  S := THL7SubComponent.Create('""', FEncoding);
  try
    Assert.AreEqual('""', S.EncodedValue(FEncoding));
  finally
    S.Free;
  end;
end;

{ TComponentTests }

procedure TComponentTests.Setup;
begin
  FEncoding := THL7Encoding.Create;
end;

procedure TComponentTests.TearDown;
begin
  FreeAndNil(FEncoding);
end;

procedure TComponentTests.Create_NoDelimiter_HasOneSubComponent;
var
  C: THL7Component;
begin
  C := THL7Component.Create('abc', FEncoding);
  try
    Assert.AreEqual(1, Integer(C.SubComponents.Count));
    Assert.IsFalse(C.IsSubComponentized);
    Assert.AreEqual('abc', C.SubComponentAt(1).Value);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_WithAmpersands_SplitsInOrder;
var
  C: THL7Component;
begin
  C := THL7Component.Create('a&b&c', FEncoding);
  try
    Assert.AreEqual(3, Integer(C.SubComponents.Count));
    Assert.IsTrue(C.IsSubComponentized);
    Assert.AreEqual('a', C.SubComponentAt(1).Value);
    Assert.AreEqual('b', C.SubComponentAt(2).Value);
    Assert.AreEqual('c', C.SubComponentAt(3).Value);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_EmptyText_HasOneEmptySubComponent;
var
  C: THL7Component;
begin
  C := THL7Component.Create('', FEncoding);
  try
    Assert.AreEqual(1, Integer(C.SubComponents.Count));
    Assert.AreEqual('', C.SubComponentAt(1).Value);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_EmptyMiddlePart_IsKept;
var
  C: THL7Component;
begin
  C := THL7Component.Create('a&&c', FEncoding);
  try
    Assert.AreEqual(3, Integer(C.SubComponents.Count));
    Assert.AreEqual('', C.SubComponentAt(2).Value);
    Assert.AreEqual('c', C.SubComponentAt(3).Value);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_NoValue_HasNoSubComponents;
var
  C: THL7Component;
begin
  // Same as upstream: nothing to split until a value is set.
  C := THL7Component.Create(FEncoding);
  try
    Assert.AreEqual(0, Integer(C.SubComponents.Count));
    Assert.IsFalse(C.IsSubComponentized);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.SubComponentAt_OutOfRange_RaisesEHL7Exception;
var
  C: THL7Component;
  RaisedAtZero, RaisedPastEnd: Boolean;
begin
  C := THL7Component.Create('a&b', FEncoding);
  try
    RaisedAtZero := False;
    try
      C.SubComponentAt(0);
    except
      on EHL7Exception do
        RaisedAtZero := True;
    end;
    RaisedPastEnd := False;
    try
      C.SubComponentAt(3);
    except
      on EHL7Exception do
        RaisedPastEnd := True;
    end;
    Assert.IsTrue(RaisedAtZero, 'position 0');
    Assert.IsTrue(RaisedPastEnd, 'position 3');
  finally
    C.Free;
  end;
end;

procedure TComponentTests.TryGetSubComponent_InAndOutOfRange;
var
  C: THL7Component;
  S: THL7SubComponent;
begin
  C := THL7Component.Create('a&b', FEncoding);
  try
    Assert.IsTrue(C.TryGetSubComponent(2, S));
    Assert.AreEqual('b', S.Value);
    Assert.IsFalse(C.TryGetSubComponent(3, S));
    Assert.IsNull(S);
    Assert.IsFalse(C.TryGetSubComponent(0, S));
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Value_DecodesTheWholeText_PartsKeepTheirOwnEscapes;
var
  C: THL7Component;
begin
  // \T\ is an escaped '&', so it is text, not a split point.
  C := THL7Component.Create('a\T\b&c', FEncoding);
  try
    Assert.AreEqual('a&b&c', C.Value);
    Assert.AreEqual(2, Integer(C.SubComponents.Count));
    Assert.AreEqual('a&b', C.SubComponentAt(1).Value);
    Assert.AreEqual('a\T\b', C.SubComponentAt(1).UndecodedValue);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.SetValue_RebuildsTheSubComponents;
var
  C: THL7Component;
begin
  C := THL7Component.Create('a&b', FEncoding);
  try
    Assert.AreEqual(2, Integer(C.SubComponents.Count));
    C.Value := 'x&y&z';
    Assert.AreEqual(3, Integer(C.SubComponents.Count));
    C.Value := 'only';
    Assert.AreEqual(1, Integer(C.SubComponents.Count));
    Assert.IsFalse(C.IsSubComponentized);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_PresentButNull_HasOneNullSubComponent;
var
  C: THL7Component;
begin
  C := THL7Component.Create('""', FEncoding);
  try
    Assert.IsTrue(C.IsNull);
    Assert.AreEqual(1, Integer(C.SubComponents.Count));
    Assert.IsTrue(C.SubComponentAt(1).IsNull);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.Create_AsDelimiter_KeepsWholeValueAsOneSubComponent;
var
  C: THL7Component;
begin
  C := THL7Component.Create(FEncoding, True);
  try
    C.Value := 'a&b';
    Assert.AreEqual(1, Integer(C.SubComponents.Count));
    Assert.AreEqual('a&b', C.SubComponentAt(1).Value);
  finally
    C.Free;
  end;
end;

procedure TComponentTests.ParseAll_BuildsChildrenWithoutChangingText;
var
  C: THL7Component;
begin
  C := THL7Component.Create('a&b', FEncoding);
  try
    C.ParseAll;
    Assert.AreEqual('a&b', C.UndecodedValue);
    Assert.AreEqual(2, Integer(C.SubComponents.Count));
  finally
    C.Free;
  end;
end;

procedure TComponentTests.AppendTo_EscapedParts_RoundTrips;
var
  C: THL7Component;
  B: TStringBuilder;
begin
  C := THL7Component.Create('a\F\b&c\S\d&e', FEncoding);
  B := TStringBuilder.Create;
  try
    C.AppendTo(B, FEncoding);
    Assert.AreEqual('a\F\b&c\S\d&e', B.ToString);
  finally
    B.Free;
    C.Free;
  end;
end;

procedure TComponentTests.AppendTo_NullPart_KeepsQuotes;
var
  C: THL7Component;
  B: TStringBuilder;
begin
  C := THL7Component.Create('a&""&c', FEncoding);
  B := TStringBuilder.Create;
  try
    C.AppendTo(B, FEncoding);
    Assert.AreEqual('a&""&c', B.ToString);
  finally
    B.Free;
    C.Free;
  end;
end;

procedure TComponentTests.AppendTo_EmptyComponent_AppendsNothing;
var
  C: THL7Component;
  B: TStringBuilder;
begin
  C := THL7Component.Create(FEncoding);
  B := TStringBuilder.Create;
  try
    C.AppendTo(B, FEncoding);
    Assert.AreEqual('', B.ToString);
  finally
    B.Free;
    C.Free;
  end;
end;

procedure TComponentTests.AppendTo_PartWithDelimiterInText_EscapesIt;
var
  C: THL7Component;
  B: TStringBuilder;
begin
  C := THL7Component.Create('a&b', FEncoding);
  B := TStringBuilder.Create;
  try
    // A sub-component set from code holds raw text. Plain 'x|y' has a field
    // delimiter that must be escaped when written back.
    C.SubComponentAt(1).Value := 'x|y';
    C.AppendTo(B, FEncoding);
    Assert.AreEqual('x\F\y&b', B.ToString);
  finally
    B.Free;
    C.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TSubComponentTests);
  TDUnitX.RegisterTestFixture(TComponentTests);

end.
