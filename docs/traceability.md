# Traceability

Stub. Add one row per test as it is written. Completed on day 8.
"Not run" means no run seen yet. Update the result only after running the exe.

| Requirement | DUnitX test | Result |
| --- | --- | --- |
| REQ-01 | (to be written, needs the message class) | not run |
| REQ-02 | (to be written, needs the message class) | not run |
| REQ-03 | `TExceptionTests.Constants_BadMessage_HasUpstreamText` | pass (2026-12-15) |
| REQ-03 | `TEncodingTests.EvaluateDelimiters_TooShort_RaisesBadMessage` | pass (2026-12-15) |
| REQ-03 | `TEncodingTests.EvaluateSegmentDelimiter_NoneFound_RaisesBadMessage` | pass (2026-12-15) |
| REQ-03 | (still to be written: no MSH, no `MSH.10`, needs the message class) | not run |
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
