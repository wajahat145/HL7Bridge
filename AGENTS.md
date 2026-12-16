# HL7Bridge

Learning port of the C# parser Efferent HL7-V2 (MIT) to Delphi 13 Community
Edition. VCL form, FireDAC + SQLite log, DUnitX tests, REST call to a .NET 8
API. Built so far: one parser and one form. Planned: two tables and one
endpoint. Build only the agreed scope, which the author keeps in a private,
git-ignored notes file on their machine. Never commit it or quote it in public
files. If it is not there, ask first.

The author knows C# well, Delphi barely. Do not translate C# habits line by
line. Delphi objects are not garbage collected, so you free what you create.

## Honesty rules (if a task would break one, stop and say so)

1. It is a learning port with credit. Never write "built from scratch".
2. Never call it production software or a medical device.
3. Name Efferent, Inc. as original author. Never remove or alter their
   copyright line in `LICENSE` or their entry in `NOTICE.md`. Every ported unit
   gets the header below.
4. Do not claim it beats existing Delphi HL7 libraries, or that it has
   certification or standards compliance. The quality documents are an
   awareness exercise only.
5. Never claim something was built, tested or leak-free unless you ran it.
6. Community Edition is for learning and a public demo. Not for client work.

## Commands

**Delphi code is built in the IDE, not from the command line.** Delphi 13
Community Edition does not support command line compiling (verified 14 Dec
2026: `dcc32.exe` prints "This version of the product does not support command
line compiling."). Do not try `dcc32`, `msbuild` on a `.dproj`, or workarounds.
You write the code. The author builds in RAD Studio (Shift+F9) and pastes any
compiler output. Until then, say "not built, not run". Never report a pass you
did not see.

Once the author has built, you may run the resulting exe from a shell:

```bash
tests/Win64/Debug/HL7BridgeTests.exe       # DUnitX console runner (path unverified until first build)
dotnet build api/Hl7Bridge.Api
dotnet run --project api/Hl7Bridge.Api
```

- Keep the API on `net8.0` even if a newer SDK is installed.
- **The test project is Win64.** On this install the precompiled DUnitX units
  exist for Win64 only (Release is complete, Debug has one file) and none for
  Win32. FireDAC SQLite exists for both. The app stays Win32. The test project
  defaults to the Debug configuration, which should still find the release
  DUnitX units unless "use debug DCUs" is switched on. Unverified until the
  first build. If it fails, try the Release configuration and fix the path above.
- `ReportMemoryLeaksOnShutdown := True` is unguarded in the test `.dpr` and
  under `{$IFDEF DEBUG}` in the app `.dpr`.
- DUnitX filters for single fixtures: run the test exe with `--help` and check
  the options on first use. They are not verified yet.
- Warnings and hints in new code count as failures.
- `.dproj` and `.dpr` normally come from the IDE. The first versions here were
  generated from the `SDIAPP.dproj` template and the standard DUnitX runner by
  hand, at the author's request, and have not been opened in the IDE. If the IDE
  rejects or rewrites them, trust the IDE's version. Do not hand-edit them
  further. Add units through the IDE, or tell the author which `DCCReference`
  lines to add.
- Install: RAD Studio 37.0, `C:\Program Files (x86)\Embarcadero\Studio\37.0`.

## Definition of done

1. App and tests build in the IDE with no errors, warnings or hints in new
   code (the author confirms).
2. Full DUnitX suite passes.
3. App and test exe close with no leak report.
4. Every `Create` has a `Free`, with ownership stated in a comment.
5. The test names the requirement it covers in a comment (`// REQ-03`) and has a
   row in `docs/traceability.md`. `README.md` roadmap and the private
   notes updated if scope moved.

## When stuck

- Same failure after 3 attempts: stop and report the command, output and your
  best guess.
- Never delete, skip or loosen a test, or switch off leak reporting, to get
  green.
- FireDAC SQLite missing: report it. Do not swap the database.

## Never touch

- Efferent's copyright line in `LICENSE`, their entry in `NOTICE.md`. Ask
  before any other edit to either file.
- Existing `samples/*.hl7`. They are CR-separated: never reformat or re-save.
  New samples must also use CR (`\r`) between segments, written by a script or a
  hex-safe editor, never by a tool that converts line endings.
- The `src/Legacy` "before" form, except in the "legacy: after" commit.
- Branch `bug-hunt/seeded-leak`. Do not commit there unless asked. The seeded
  leak never goes on `main`. The log, `docs/bug-hunt.md`, lives on `main`.
- Never commit `*.db`, `__history/`, `*.local` or `Win32/` output.
- No real patient data and no secrets in code, tests, samples or commits. Sample
  data is invented. The API base URL comes from config.

## Architecture rules

`App` may use `Core`, `Data`, `Client`. `Data` and `Client` may use `Core`.
`Core` uses none of them.

1. `src/Core` `uses` clauses contain `System.*` only. No `Vcl.*`, `FireDAC.*`,
   `Winapi.*` or `REST.*`.
2. Forms hold no logic. An `OnClick` reads input, calls one routine in a
   non-form unit, shows the result. Exception: `src/Legacy`.
3. All SQL lives in `src/Data` and uses parameters. No concatenation or
   `Format()` into SQL text.
4. Message and patient inserts share one transaction. One index only, on the
   log search column, explained in the README SQL note.
5. Tables: `messages` (raw text, type, `control_id` unique, received time, ACK)
   and `patients` (PID fields, foreign key to `messages`). The unique control id
   stops the same message being processed twice.
6. The Delphi side knows the API's JSON shape, nothing about .NET internals.
7. No empty `except`. Catch a specific class, log or show it, re-raise if the
   caller must know. Raise `EHL7Exception` or another specific class, never
   bare `Exception`.
8. No `ShowMessage` outside `src/App`.

## Memory

- `Create`, then `try`, then `finally Free`. `Create` goes before the `try`.
- A class frees its fields in `Destroy`. Override `Destroy`, not `Free`.
- `TObjectList<T>.Create(True)` owns its items. Do not also free them by hand.
- Methods taking or returning an object say "caller frees" or "owned by X".
- For reference-counted classes (`TInterfacedObject` and its descendants), never
  hold an object reference and an interface reference to the same instance. The
  interface count can free it under you. `src/Core` uses plain classes with
  explicit `Free`. Interfaces only where VCL or REST require them.
- `ReportMemoryLeaksOnShutdown := True` in both `.dpr` files: under
  `{$IFDEF DEBUG}` in the app, unguarded in the test project if it builds as
  Release (see Commands). A leak report is a failing test.

## Porting rules

1. Rewrite each class yourself. No mechanical conversion. Explain every
   non-obvious line in the change summary.
2. Order: `THL7Encoding`, `EHL7Exception`, element base, `THL7SubComponent`,
   `THL7Component`, `THL7Field`, `THL7Segment`, `THL7Message`.
3. Header on every ported unit:

   ```pascal
   {
     Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
     Original: https://github.com/Efferent-Health/HL7-V2
     Copyright (c) 2025 Efferent, Inc.
     This unit is a rewrite for learning purposes, not a copy.
   }
   ```

4. Delphi strings are 1-based (`S[i]`, `Copy`, `Pos`). `TStringBuilder`,
   `SplitString` and dynamic arrays are 0-based. HL7 paths are 1-based.
   Convert in one place and comment it.
5. Upstream behaviour wins unless it is a clear bug. Say so in a comment if the
   port differs on purpose.

## HL7 v2 facts

- Segments end with CR (`#13`). Accept LF or CRLF on input only.
- Default delimiters come from `MSH.2`: field `|`, component `^`, repetition
  `~`, escape `\`, sub-component `&`.
- `MSH.1` is the field separator itself, `MSH.2` is `^~\&`. The first field
  after the segment name is `MSH.1`, not `MSH.0`. Test it. (Checked against
  upstream: `FieldList[i]` is `MSH.(i+1)`.)
- Upstream rejects a message that does not start with `MSH`, has fewer than 11
  field separators in MSH, or has no `MSH.10`. The port raises `EHL7Exception`
  in the same cases. Test it.
- Paths are `SEG.field.component.subcomponent`, 1-based. `PID.5.1` is family name.
- Escape sequences decode on read and encode on write: `\F\` field, `\S\`
  component, `\T\` sub-component, `\R\` repetition, `\E\` escape, `\Xhh..\` hex.
- Round trip of an unchanged message gives identical text, trailing empties kept.
- ACK code comes from the API response (`AA`, `AE`, `AR`). Never hard-code it.
- Store `PID.5` exactly as received. No trim, no case change.

## Testing

- DUnitX in `tests/`, one fixture per class, behaviour names such as
  `GetValue_PidFiveOne_ReturnsFamilyName`. Fixtures free in `[TearDown]`.
- At least 20 tests: empty fields, escapes, repetitions, path get and set, MSH
  special case, malformed message raises, round trip.
- Test first for any value that can reach a label or bill: `PID.3` ids, `PID.5`
  name, `PID.7` birth date, `MSH.10` control id.
- Each `REQ-nn` in `docs/requirements.md` maps to a test in
  `docs/traceability.md`. Both files are stubs. Add a row as each test is
  written. The full list of 10 requirements is still to be completed.

## Conventions

- Units are `HL7Bridge.<Area>.<Thing>`, file name matches. One class per unit
  in `src/Core` unless two are tiny and tightly bound.
- Commit subjects start `port`, `test`, `refactor`, `data`, `client`, `api`,
  `fix` or `docs`. The Legacy pair is "legacy: before" and "legacy: after".
