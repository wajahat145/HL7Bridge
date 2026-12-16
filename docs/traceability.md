# Traceability

Stub. Add one row per test as it is written. Completed on day 8.
"Not run" means no run seen yet. Update the result only after running the exe.

| Requirement | DUnitX test | Result |
| --- | --- | --- |
| REQ-01 | `TSegmentTests.Serialize_Pid_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TSegmentTests.Serialize_Msh_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TSegmentTests.Serialize_EscapesRepetitionsAndNull_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TMessageTests.SerializeMessage_Unchanged_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TMessageTests.SerializeMessage_TrailingEmptyFields_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TMessageTests.SerializeMessage_EscapesAndRepetitions_RoundTrips` | pass (2026-12-16) |
| REQ-01 | `TMessageTests.ParseMessage_VerifyRoundTrip_ReturnsTrue` | pass (2026-12-16) |
| REQ-01 | `TMessageTests.SerializeMessage_AfterForceFullParse_RoundTrips` | pass (2026-12-16) |
| REQ-02 | `TSegmentTests.Create_Pid_FieldFiveIsThePatientName` | pass (2026-12-16) |
| REQ-02 | `TMessageTests.GetValue_PidFiveOne_ReturnsFamilyName` | pass (2026-12-16) |
| REQ-02 | `TMessageTests.GetValue_PidFive_ReturnsNameExactlyAsReceived` | pass (2026-12-16) |
| REQ-03 | `TExceptionTests.Constants_BadMessage_HasUpstreamText` | pass (2026-12-15) |
| REQ-03 | `TEncodingTests.EvaluateDelimiters_TooShort_RaisesBadMessage` | pass (2026-12-15) |
| REQ-03 | `TEncodingTests.EvaluateSegmentDelimiter_NoneFound_RaisesBadMessage` | pass (2026-12-15) |
| REQ-03 | `TMessageTests.ParseMessage_EmptyText_RaisesEHL7Exception` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.ParseMessage_NotStartingWithMsh_RaisesEHL7Exception` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.ParseMessage_TooFewMshFields_RaisesEHL7Exception` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.ParseMessage_NoMshTen_RaisesEHL7Exception` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.ParseMessage_BadSegmentName_RaisesEHL7Exception` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.ParseMessage_BadMessage_ErrorCodeIsBadMessage` | pass (2026-12-16) |
| REQ-03 | `TMessageTests.GetValue_MshTen_ReturnsControlId` | pass (2026-12-16) |
| REQ-04 | `TEncodingTests.Encode_PlainText_IsUnchanged` | pass (2026-12-15) |
| REQ-04 | `TEncodingTests.Encode_EveryDelimiter_IsEscaped` | pass (2026-12-15) |
| REQ-04 | `TEncodingTests.Encode_CrAndLf_BecomeHexEscapes` | pass (2026-12-15) |
| REQ-04 | `TEncodingTests.Decode_StandardSequences_GiveTheDelimiters` | pass (2026-12-15) |
| REQ-04 | `TEncodingTests.Decode_ReversesEncode` | pass (2026-12-15) |
| REQ-04 | `TSubComponentTests.Create_EscapedText_ValueDecodesAndUndecodedKeepsRaw` | pass (2026-12-15) |
| REQ-04 | `TSubComponentTests.EncodedValue_EscapedText_RoundTrips` | pass (2026-12-15) |
| REQ-04 | `TComponentTests.Value_DecodesTheWholeText_PartsKeepTheirOwnEscapes` | pass (2026-12-15) |
| REQ-04 | `TComponentTests.AppendTo_PartWithDelimiterInText_EscapesIt` | pass (2026-12-15) |
| REQ-01 | `TFieldTests.AppendTo_Components_RoundTrips` | pass (2026-12-15) |
| REQ-01 | `TFieldTests.AppendTo_Repetitions_RoundTrips` | pass (2026-12-15) |
| REQ-01 | `TFieldTests.AppendTo_EscapesAndSubComponents_RoundTrips` | pass (2026-12-15) |
| REQ-01 | `TFieldTests.AppendTo_PresentButNull_KeepsQuotes` | pass (2026-12-15) |
| REQ-04 | `TFieldTests.Create_EscapedTilde_IsNotARepetition` | pass (2026-12-15) |
| REQ-04 | `TFieldTests.Value_DecodesTheWholeText` | pass (2026-12-15) |
| REQ-04 | `TFieldTests.AppendTo_ComponentWithCaret_EscapesIt` | pass (2026-12-15) |
| REQ-04 | `TSegmentTests.Create_EscapedField_ValueDecodes` | pass (2026-12-16) |
| REQ-04 | `TMessageTests.GetValue_EscapedField_DecodesOnce` | pass (2026-12-16) |
| REQ-02 | `TMessageViewTests.Summary_Sample_ReturnsPatientNameAndId` | pass (2026-12-16) |
| REQ-02 | `TMessageViewTests.Summary_NameWithSpacesAndCase_IsNotChanged` | pass (2026-12-16) |
| REQ-01 | `TMessageViewTests.RoundTrips_UnchangedMessage_IsTrue` | pass (2026-12-16) |
| REQ-03 | `TMessageViewTests.Create_NotAMessage_RaisesEHL7Exception` | pass (2026-12-16) |
