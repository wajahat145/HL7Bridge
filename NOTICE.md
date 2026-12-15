# Third-party notices

## Efferent HL7-V2 (MIT)

The parser in `src/Core/` is a Delphi port, written class by class, of the
C# library **HL7-V2** by Efferent, Inc.

- Source: <https://github.com/Efferent-Health/HL7-V2>
- License: MIT, Copyright (c) 2025 Efferent, Inc. The full notice is kept in
  [`LICENSE`](./LICENSE).

## What is and is not original here

| Part | Origin |
| --- | --- |
| `src/Core/` parser classes | Port of Efferent HL7-V2 to Object Pascal |
| `tests/` | Written for this repo, shaped by the upstream test names |
| `src/Data/`, `src/Client/`, `src/App/`, `api/`, `docs/` | New code for this learning project |

This is a learning port. It is not a replacement for the upstream library and
makes no claim to be production software.
