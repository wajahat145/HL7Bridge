<!-- BEGIN:delphi-agent-rules -->

# This is Delphi, not C#

The author knows C# and .NET well and Delphi barely. Do not translate C#
habits line by line. Object Pascal has no garbage collector for objects:
**you free what you create.** Read the memory rules in section 5 before
writing any class.

<!-- END:delphi-agent-rules -->

# HL7Bridge — Agent Context

Operational guide for AI coding agents working in this repository. Read this
end-to-end before touching code. When in doubt, prefer the patterns described
here over C# or generic Pascal habits.

---

## 1. What this project is

A 10-day learning project. It ports the open-source C# HL7 v2 parser
**Efferent HL7-V2** (MIT) to Delphi, wraps it in a VCL app with FireDAC and
SQLite, tests it with DUnitX, and connects it by REST to a small .NET 8 API.

Message path: pasted ADT message → ported parser → SQLite log → REST call →
.NET API → ACK back to the form.

Scope stays at **one parser, one form, two tables, one endpoint.** Do not add
features outside `docs/plan.md`.

---

## 2. Honesty rules (non-negotiable)

This repo exists partly to back up true statements about the author's
experience. Code, comments, docs and commit messages must never say
otherwise.

1. It is a **learning port with credit.** Never write "built from scratch".
2. Never describe it as **production** software or as a medical device.
3. Always name the original author: Efferent, Inc. Every ported unit starts
   with the header in section 6.
4. Keep `LICENSE` (with Efferent's copyright line) and `NOTICE.md` intact.
5. Delphi already has HL7 libraries. Do not claim this one is better.
6. Delphi Community Edition is for learning and public demos, not client
   work.
7. The quality documents (requirements, risks, traceability, checklist) are
   an awareness exercise in the style of a regulated lifecycle. Do not
   claim certification or compliance with a standard.

If a task would make any of these untrue, stop and say so.

---

## 3. Tech stack (authoritative)

| Layer         | Choice                                                         |
| ------------- | -------------------------------------------------------------- |
| Language      | Object Pascal, **Delphi 13 Community Edition**                 |
| UI            | VCL (Windows only)                                             |
| Database      | SQLite via **FireDAC** (`TFDConnection`, `TFDQuery`)           |
| Parser        | Port of Efferent HL7-V2 (C#, MIT) into `src/Core`              |
| Collections   | `System.Generics.Collections` (`TObjectList<T>`, `TDictionary`) |
| REST client   | `REST.Client` or `System.Net.HttpClient`, `System.JSON`        |
| Unit tests    | **DUnitX**                                                     |
| Leak checking | `ReportMemoryLeaksOnShutdown := True` (FastMM, debug builds)   |
| API           | .NET 8 minimal API in `api/`, C#                               |
| VCS           | Git, GitHub                                                    |

The dev machine may only have a newer .NET SDK installed. Keep the API
project on `<TargetFramework>net8.0</TargetFramework>` regardless.

If FireDAC SQLite turns out to be missing from the Community Edition install,
report it. Do not swap the database without asking.

---

## 4. Architecture at a glance

```
src/App (VCL forms, glue only)
   │
   ├──► src/Core    HL7 parser. No VCL, no FireDAC, no network.
   ├──► src/Data    FireDAC + SQLite. All SQL lives here, all parameterized.
   └──► src/Client  REST client + JSON mapping ──► api/ (.NET 8)
```

Rules:

1. **Dependency direction is one way.** `App` may use `Core`, `Data` and
   `Client`. `Data` and `Client` may use `Core`. `Core` uses none of them.
2. **`src/Core` stays pure.** Its `uses` clauses may contain `System.*` units
   only. No `Vcl.*`, `FireDAC.*`, `Winapi.*` or `REST.*`.
3. **Forms hold no logic.** An `OnClick` handler reads input, calls one
   routine in a non-form unit, and shows the result. Parsing, SQL and HTTP
   never appear in a form unit. (The `src/Legacy` form is the one deliberate
   exception, see section 9.)
4. **All SQL uses parameters** (`ParamByName` or `Params[i]`). No string
   concatenation into SQL text, no `Format()` into SQL.
5. **One transaction for message + patient.** Both inserts commit together or
   not at all.
6. **The API contract is the seam.** The Delphi side knows the JSON shape,
   nothing about .NET internals. This is the strangler fig idea: stable API
   in front, old code behind it, replaced piece by piece.
7. **Never swallow errors.** No empty `except` blocks. Catch a specific
   exception class, log or show it, and re-raise if the caller must know.

---

## 5. Memory management (the main gap this project closes)

Delphi objects are not garbage collected. Every `Create` needs exactly one
`Free`. Interfaces are reference counted, and mixing the two styles is where
bugs come from.

### Ownership rules

1. **Create, then `try`, then `finally Free`.** The `Create` goes *before*
   the `try`:

   ```pascal
   Msg := THL7Message.Create(Text);
   try
     Msg.ParseMessage;
     // ...
   finally
     Msg.Free;
   end;
   ```

   Do not put `Create` inside the `try`. If it raises, `finally` would free
   an uninitialized variable.

2. **Several locals:** nest `try/finally` blocks, or initialize all to `nil`
   first and use `FreeAndNil` in one `finally`.
3. **Fields:** an object that creates a field object frees it in its
   `Destroy`. Use `FreeAndNil` for fields that can be freed before the owner
   dies.
4. **Collections own their items.** Use `TObjectList<T>.Create(True)`
   (`OwnsObjects = True`) for children such as the segments of a message. The
   list frees them. Do not also free them by hand.
5. **Say who owns what.** Document ownership in the comment on any method
   that takes or returns an object. "Caller frees" and "owned by X" are the
   two answers.
6. **Override `Destroy`, not `Free`.** Always `inherited` at the right end.
7. **VCL components** created with an owner (`TButton.Create(Form)`) are
   freed by the owner. Do not free them yourself.

### The interface trap

- A variable of an interface type is reference counted. When the last
  reference goes, the object is destroyed.
- **Never keep both an object reference and an interface reference to the
  same instance.** If the interface count drops to zero, the object is freed
  and your object reference dangles.
- Pick one style per class. This project uses plain classes with explicit
  `Free` in `src/Core`. Interfaces are only used where the VCL or REST
  libraries require them.
- The trap is demonstrated on purpose on day 6. See `docs/bug-hunt.md`.

### Leak checking

- Both the app `.dpr` and the test `.dpr` set
  `ReportMemoryLeaksOnShutdown := True` in `{$IFDEF DEBUG}`.
- **The final build must close without a leak report.** Treat a leak report
  as a failing test.
- Day 6 seeds one leak on purpose to find it. The seeded leak lives on its
  own branch (`bug-hunt/seeded-leak`) and is documented in
  `docs/bug-hunt.md`. It never goes on `main`.

---

## 6. Porting rules

1. **Rewrite each class yourself and be able to explain every line.** No
   mechanical copy-paste conversion. If the author cannot explain a line,
   the line should not be there.
2. **Port in this order:** `THL7Encoding`, `EHL7Exception`, the element base
   class, `THL7SubComponent`, `THL7Component`, `THL7Field`, `THL7Segment`,
   `THL7Message`. Read the matching upstream file first, then write the unit.
3. **Header on every ported unit:**

   ```pascal
   {
     Ported to Delphi from Efferent HL7-V2 (C#), MIT License.
     Original: https://github.com/Efferent-Health/HL7-V2
     Copyright (c) 2025 Efferent, Inc.
     This unit is a rewrite for learning purposes, not a copy.
   }
   ```

4. **Pascal idioms over C# idioms.** Use `TObjectList<T>` instead of
   `List<T>`, `try/finally` instead of `using`, `raise EHL7Exception.Create`
   instead of `throw`, properties with `read`/`write`, `string` (UTF-16) with
   `TStringBuilder` or `SplitString` for splitting and joining.
5. **Strings are 1-based on desktop Delphi** for `S[1]` and `Copy`. HL7 paths
   (`PID.5.1`) are also 1-based. Do not mix the two up: convert at one
   place and comment it.
6. **Upstream behaviour wins** unless it is a clear bug. If the port differs
   from upstream on purpose, say so in a comment.
7. Upstream test names are a useful starting list for what to cover. Write
   the Delphi tests yourself.

---

## 7. HL7 v2 facts to get right

- Segments are separated by **CR** (`#13`), not CRLF. Split on CR, and be
  tolerant of LF or CRLF only on input, never on output.
- Default delimiters from `MSH.2`: field `|`, component `^`, repetition `~`,
  escape `\`, sub-component `&`.
- **MSH is special.** `MSH.1` is the field separator character itself and
  `MSH.2` is the encoding characters `^~\&`. The first real field after the
  segment name is `MSH.1`, not `MSH.0`. Test this.
- Paths are `SEG.field.component.subcomponent`, 1-based, with an optional
  repetition index. `PID.5.1` is the family name.
- Escape sequences: `\F\` field, `\S\` component, `\T\` sub-component, `\R\`
  repetition, `\E\` escape, `\Xhh..\` hex bytes. Decode on read, encode on
  write.
- **Round trip:** parsing and re-serializing an unchanged message must give
  identical text. Trailing empty fields are not dropped.
- The ACK code comes from the API response: `AA` accepted, `AE` error, `AR`
  rejected. Never hard-code `AA`.
- Sample data is invented. Never put real patient data in this repo, in
  tests, or in commit messages.

---

## 8. Data and SQL

- Connection: `TFDConnection` with `DriverID=SQLite`. The database file is
  created next to the exe and is git-ignored (`*.db`).
- Tables: `messages` (raw text, type, **control id unique**, received time,
  ACK) and `patients` (fields from PID, foreign key to `messages`).
- **Parameters, always:**

  ```pascal
  Q.SQL.Text := 'INSERT INTO messages (control_id, raw_text) VALUES (:cid, :raw)';
  Q.ParamByName('cid').AsString := ControlId;
  Q.ParamByName('raw').AsString := RawText;
  Q.ExecSQL;
  ```

- **Transaction around the pair:**

  ```pascal
  Conn.StartTransaction;
  try
    // insert message, insert patient
    Conn.Commit;
  except
    Conn.Rollback;
    raise;
  end;
  ```

- One index only, on the column the log is searched by. Write the reason and
  the query it serves in the README SQL note.
- Store PID.5 family name **exactly as received.** No trim, no case change.

---

## 9. The Legacy form (day 5)

`src/Legacy/` holds one form that is **deliberately bad**: logic in the
button click, SQL built by joining strings. It is committed first as the
"before", then refactored in a separate commit as the "after":

- logic moves into a unit in `src/Core` or `src/Data`,
- tests are written around it,
- string SQL becomes parameters.

Keep the two commits separate, with messages that say "legacy: before" and
"legacy: after". Do not fix the "before" form by accident while working on
something else. Never copy its patterns into other code.

---

## 10. Testing

- Framework: **DUnitX**, project in `tests/`.
- One fixture per class or area. Names say behaviour:
  `GetValue_PidFiveOne_ReturnsFamilyName`.
- At least **20 tests**, covering empty fields, escapes, repetitions, path
  get and set, the MSH special case and the round trip.
- Each test fixture frees what it creates, in `[TearDown]`.
- **Tests first for label and billing values.** Anything that could end up
  on a label or a bill (patient name, ids, dates, dose-like values) gets a
  test before the code.
- Each requirement `REQ-nn` in `docs/requirements.md` maps to at least one
  test in `docs/traceability.md`. Add the row in the same change as the test.
- Run the suite and start the app once with leak reporting on before
  proposing a change.

---

## 11. Commands

Run from a RAD Studio command prompt, or call `rsvars.bat` first (it sits in
the `bin` folder of the RAD Studio install).

```bash
# Delphi
msbuild src/App/HL7Bridge.dproj /t:Build /p:Config=Debug /p:Platform=Win32
msbuild tests/HL7BridgeTests.dproj /t:Build /p:Config=Debug /p:Platform=Win32
tests/Win32/Debug/HL7BridgeTests.exe

# .NET API
dotnet build api
dotnet run --project api/Hl7Bridge.Api
```

Project files (`.dproj`, `.dpr`) are created by the IDE. If they do not
exist yet, say so. Do not hand-write a `.dproj`.

---

## 12. Directory map

```
src/
├── Core/        Parser port. No VCL / FireDAC / network units.
├── Data/        FireDAC, schema, message log
├── Client/      REST client, JSON mapping
├── App/         VCL project and forms (glue only)
└── Legacy/      Day 5 "before/after" form
tests/           DUnitX project and fixtures
api/             .NET 8 minimal API
samples/         Invented HL7 messages (*.hl7, CR-separated, never reformat)
docs/
├── plan.md             10-day plan and definition of done
├── requirements.md     (day 8) 10 numbered requirements
├── risks.md            (day 8) 5 hazards: cause, effect, control
├── traceability.md     (day 8) requirement → test
├── review-checklist.md (day 8) memory, SQL, errors, tests, label/billing
├── glossary.md         (day 8) pharmacy and chemotherapy terms
└── bug-hunt.md         (day 6) seeded leak, found and fixed
```

Files marked with a day do not exist until that day.

---

## 13. Coding conventions

- Delphi style: `T` prefix for classes, `E` for exceptions, `I` for
  interfaces, `F` for private fields, `A` for parameters.
- Units are named `HL7Bridge.<Area>.<Thing>`, for example
  `HL7Bridge.Core.Message`. File name matches the unit name.
- One class per unit in `src/Core`, unless two are tiny and tightly bound.
- Prefer `const` parameters for strings and objects you do not take
  ownership of.
- Keep `interface` sections small. Put helpers in `implementation`.
- Raise specific exceptions (`EHL7Exception`, `EDuplicateMessage`,
  `EBridgeError`), never a bare `Exception`.
- No `ShowMessage` outside `src/App`.
- CRLF line endings in Pascal files (set in `.gitattributes`).
- Commit messages: short imperative subject. Say "port", "test", "refactor"
  or "docs" so the history reads as a story.

---

## 14. Adding a feature — checklist

1. Check `docs/plan.md`. If it is not there, ask before building it.
2. Decide the layer: parser logic in `Core`, SQL in `Data`, HTTP in `Client`,
   wiring in `App`.
3. Write the test first if the value can reach a label or a bill.
4. Implement. Check every `Create` has a `Free`, and say who owns each
   object in a comment.
5. Use parameters for every SQL statement.
6. Add or update the requirement and its traceability row if behaviour
   changed.
7. Build, run the suite, run the app once with leak reporting on.
8. Update `README.md` (roadmap status) and `docs/plan.md` if scope moved.

---

## 15. Where to look when stuck

- What to build next and when → `docs/plan.md`
- How the original works → <https://github.com/Efferent-Health/HL7-V2>
  (`src/Message.cs`, `src/Segment.cs`, `src/Field.cs`, `src/Component.cs`,
  `src/HL7Encoding.cs`)
- Language rules → the Object Pascal Handbook
- Leaks and ownership → section 5 and `docs/bug-hunt.md`
- What may be claimed about this project → section 2
