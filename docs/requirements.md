# Requirements

Stub. Started early so tests can name the requirement they cover. The full
list of 10 is still to be completed. This is an awareness exercise, not a
certified process.

| ID | Requirement | Status |
| --- | --- | --- |
| REQ-01 | A parsed message that is not changed serializes back to identical text | draft |
| REQ-02 | `PID.5` family name is stored exactly as received | draft |
| REQ-03 | A message that does not start with MSH, or has no `MSH.10`, raises `EHL7Exception` | draft |
| REQ-04 | Escape sequences decode on read and encode on write, and decoding an encoded value returns the original | draft |
