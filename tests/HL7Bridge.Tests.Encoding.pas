unit HL7Bridge.Tests.Encoding;

interface

uses
  DUnitX.TestFramework,
  HL7Bridge.Core.Encoding;

type
  [TestFixture]
  TEncodingTests = class
  private
    FEncoding: THL7Encoding; // owned by the fixture, created in Setup, freed in TearDown
  public
    [Setup]
    procedure Setup;
    [TearDown]
    procedure TearDown;

    { delimiters }
    [Test]
    procedure Create_Defaults_AreStandardHL7;
    [Test]
    procedure EvaluateDelimiters_Standard_SetsAllFive;
    [Test]
    procedure EvaluateDelimiters_Custom_SetsAllFive;
    [Test]
    procedure EvaluateDelimiters_EscapeLeftOut_SwitchesEscapeOff;
    [Test]
    // REQ-03
    procedure EvaluateDelimiters_TooShort_RaisesBadMessage;

    { segment delimiter }
    [Test]
    procedure EvaluateSegmentDelimiter_Cr_FindsCr;
    [Test]
    procedure EvaluateSegmentDelimiter_CrLf_FindsCrLf;
    [Test]
    procedure EvaluateSegmentDelimiter_Lf_FindsLf;
    [Test]
    // REQ-03
    procedure EvaluateSegmentDelimiter_NoneFound_RaisesBadMessage;

    { encode }
    [Test]
    // REQ-04
    procedure Encode_PlainText_IsUnchanged;
    [Test]
    procedure Encode_Empty_IsEmpty;
    [Test]
    // REQ-04
    procedure Encode_EveryDelimiter_IsEscaped;
    [Test]
    // REQ-04
    procedure Encode_CrAndLf_BecomeHexEscapes;
    [Test]
    procedure Encode_BoldAndBreakMarkup_BecomeHNAndBr;
    [Test]
    procedure Encode_LoneLessThan_IsUnchanged;

    { decode }
    [Test]
    procedure Decode_NoEscape_IsUnchanged;
    [Test]
    // REQ-04
    procedure Decode_StandardSequences_GiveTheDelimiters;
    [Test]
    // REQ-04
    procedure Decode_ReversesEncode;
    [Test]
    procedure Decode_BoldAndBreak_GiveMarkup;
    [Test]
    procedure Decode_HexOneByte_GivesThatCharacter;
    [Test]
    procedure Decode_HexTwoBytesWithZeroHigh_GivesThatCharacter;
    [Test]
    procedure Decode_HexCrLf_GivesCrLf;
    [Test]
    procedure Decode_HexUtf8_GivesAccentedLetter;
    [Test]
    procedure Decode_UnknownSequence_KeepsItsText;
    [Test]
    procedure Decode_UnclosedEscape_IsKept;
    [Test]
    procedure Decode_TrailingLoneEscape_IsKept;
    [Test]
    procedure Decode_OddLengthHex_GivesNothing;
    [Test]
    procedure Decode_NonHexDigits_GiveNothing;
    [Test]
    procedure Decode_CustomEscapeCharacter_IsUsed;

    { hex helper }
    [Test]
    procedure DecodeHexString_Pairs_GiveCharacters;
    [Test]
    procedure DecodeHexString_Empty_IsEmpty;
  end;

implementation

uses
  System.SysUtils,
  HL7Bridge.Core.Exceptions;

procedure TEncodingTests.Setup;
begin
  FEncoding := THL7Encoding.Create;
end;

procedure TEncodingTests.TearDown;
begin
  FreeAndNil(FEncoding);
end;

{ delimiters }

procedure TEncodingTests.Create_Defaults_AreStandardHL7;
begin
  Assert.AreEqual('|^~\&', FEncoding.AllDelimiters);
  Assert.AreEqual(#13, FEncoding.SegmentDelimiter);
  Assert.AreEqual('""', FEncoding.PresentButNull);
end;

procedure TEncodingTests.EvaluateDelimiters_Standard_SetsAllFive;
begin
  FEncoding.EvaluateDelimiters('|^~\&');
  Assert.AreEqual('|', string(FEncoding.FieldDelimiter));
  Assert.AreEqual('^', string(FEncoding.ComponentDelimiter));
  Assert.AreEqual('~', string(FEncoding.RepeatDelimiter));
  Assert.AreEqual('\', string(FEncoding.EscapeCharacter));
  Assert.AreEqual('&', string(FEncoding.SubComponentDelimiter));
end;

procedure TEncodingTests.EvaluateDelimiters_Custom_SetsAllFive;
begin
  FEncoding.EvaluateDelimiters('#$*@!');
  Assert.AreEqual('#', string(FEncoding.FieldDelimiter));
  Assert.AreEqual('$', string(FEncoding.ComponentDelimiter));
  Assert.AreEqual('*', string(FEncoding.RepeatDelimiter));
  Assert.AreEqual('@', string(FEncoding.EscapeCharacter));
  Assert.AreEqual('!', string(FEncoding.SubComponentDelimiter));
end;

procedure TEncodingTests.EvaluateDelimiters_EscapeLeftOut_SwitchesEscapeOff;
begin
  // MSH.2 is "^~&" here, so the fifth character is the next field separator.
  FEncoding.EvaluateDelimiters('|^~&|');
  Assert.AreEqual(0, Ord(FEncoding.EscapeCharacter));
  Assert.AreEqual('&', string(FEncoding.SubComponentDelimiter));
  Assert.AreEqual('|^~&', FEncoding.AllDelimiters);
end;

procedure TEncodingTests.EvaluateDelimiters_TooShort_RaisesBadMessage;
var
  Code: string;
begin
  Code := '';
  try
    FEncoding.EvaluateDelimiters('|^~');
  except
    on E: EHL7Exception do
      Code := E.ErrorCode;
  end;
  Assert.AreEqual(EHL7Exception.BadMessage, Code);
end;

{ segment delimiter }

procedure TEncodingTests.EvaluateSegmentDelimiter_Cr_FindsCr;
begin
  FEncoding.EvaluateSegmentDelimiter('MSH|x' + #13 + 'PID|y');
  Assert.AreEqual(#13, FEncoding.SegmentDelimiter);
end;

procedure TEncodingTests.EvaluateSegmentDelimiter_CrLf_FindsCrLf;
begin
  FEncoding.EvaluateSegmentDelimiter('MSH|x' + #13#10 + 'PID|y');
  Assert.AreEqual(#13#10, FEncoding.SegmentDelimiter);
end;

procedure TEncodingTests.EvaluateSegmentDelimiter_Lf_FindsLf;
begin
  FEncoding.EvaluateSegmentDelimiter('MSH|x' + #10 + 'PID|y');
  Assert.AreEqual(#10, FEncoding.SegmentDelimiter);
end;

procedure TEncodingTests.EvaluateSegmentDelimiter_NoneFound_RaisesBadMessage;
var
  Code: string;
begin
  Code := '';
  try
    FEncoding.EvaluateSegmentDelimiter('MSH|^~\&|only one segment');
  except
    on E: EHL7Exception do
      Code := E.ErrorCode;
  end;
  Assert.AreEqual(EHL7Exception.BadMessage, Code);
end;

{ encode }

procedure TEncodingTests.Encode_PlainText_IsUnchanged;
begin
  Assert.AreEqual('Doe', FEncoding.Encode('Doe'));
end;

procedure TEncodingTests.Encode_Empty_IsEmpty;
begin
  Assert.AreEqual('', FEncoding.Encode(''));
end;

procedure TEncodingTests.Encode_EveryDelimiter_IsEscaped;
begin
  Assert.AreEqual('a\F\b\S\c\R\d\E\e\T\f', FEncoding.Encode('a|b^c~d\e&f'));
end;

procedure TEncodingTests.Encode_CrAndLf_BecomeHexEscapes;
begin
  Assert.AreEqual('a\X0D\\X0A\b', FEncoding.Encode('a' + #13#10 + 'b'));
end;

procedure TEncodingTests.Encode_BoldAndBreakMarkup_BecomeHNAndBr;
begin
  Assert.AreEqual('\H\x\N\', FEncoding.Encode('<B>x</B>'));
  Assert.AreEqual('a\.br\b', FEncoding.Encode('a<BR>b'));
end;

procedure TEncodingTests.Encode_LoneLessThan_IsUnchanged;
begin
  Assert.AreEqual('a < b', FEncoding.Encode('a < b'));
end;

{ decode }

procedure TEncodingTests.Decode_NoEscape_IsUnchanged;
begin
  Assert.AreEqual('Doe^John', FEncoding.Decode('Doe^John'));
end;

procedure TEncodingTests.Decode_StandardSequences_GiveTheDelimiters;
begin
  Assert.AreEqual('|^~\&', FEncoding.Decode('\F\\S\\R\\E\\T\'));
end;

procedure TEncodingTests.Decode_ReversesEncode;
const
  Original = 'a|b^c~d\e&f';
begin
  Assert.AreEqual(Original, FEncoding.Decode(FEncoding.Encode(Original)));
end;

procedure TEncodingTests.Decode_BoldAndBreak_GiveMarkup;
begin
  Assert.AreEqual('<B>x</B><BR>', FEncoding.Decode('\H\x\N\\.br\'));
end;

procedure TEncodingTests.Decode_HexOneByte_GivesThatCharacter;
begin
  Assert.AreEqual('A', FEncoding.Decode('\X41\'));
  Assert.AreEqual('A', FEncoding.Decode('\x41\'));
end;

procedure TEncodingTests.Decode_HexTwoBytesWithZeroHigh_GivesThatCharacter;
begin
  Assert.AreEqual('A', FEncoding.Decode('\X0041\'));
end;

procedure TEncodingTests.Decode_HexCrLf_GivesCrLf;
begin
  Assert.AreEqual(#13#10, FEncoding.Decode('\X0D\\X0A\'));
end;

procedure TEncodingTests.Decode_HexUtf8_GivesAccentedLetter;
begin
  // C3 A9 is the UTF-8 encoding of U+00E9
  Assert.AreEqual(string(Char($E9)), FEncoding.Decode('\XC3A9\'));
end;

procedure TEncodingTests.Decode_UnknownSequence_KeepsItsText;
begin
  Assert.AreEqual('aZqb', FEncoding.Decode('a\Zq\b'));
end;

procedure TEncodingTests.Decode_UnclosedEscape_IsKept;
begin
  Assert.AreEqual('a\bc', FEncoding.Decode('a\bc'));
end;

procedure TEncodingTests.Decode_TrailingLoneEscape_IsKept;
begin
  Assert.AreEqual('abc\', FEncoding.Decode('abc\'));
end;

procedure TEncodingTests.Decode_OddLengthHex_GivesNothing;
begin
  Assert.AreEqual('', FEncoding.Decode('\X123\'));
end;

procedure TEncodingTests.Decode_NonHexDigits_GiveNothing;
begin
  Assert.AreEqual('', FEncoding.Decode('\XZZ\'));
end;

procedure TEncodingTests.Decode_CustomEscapeCharacter_IsUsed;
begin
  FEncoding.EvaluateDelimiters('|^~@&');
  Assert.AreEqual('a|b', FEncoding.Decode('a@F@b'));
end;

{ hex helper }

procedure TEncodingTests.DecodeHexString_Pairs_GiveCharacters;
begin
  Assert.AreEqual(#13#10, THL7Encoding.DecodeHexString('0D0A'));
end;

procedure TEncodingTests.DecodeHexString_Empty_IsEmpty;
begin
  Assert.AreEqual('', THL7Encoding.DecodeHexString(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TEncodingTests);

end.
