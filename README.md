# HL7Bridge

A small Delphi project that reads HL7 v2 messages and shows them in a VCL
form. It is a **learning port with credit**: the parser is a Delphi rewrite of
the open-source C# library [Efferent HL7-V2](https://github.com/Efferent-Health/HL7-V2)
(MIT), tested with DUnitX. The design also covers a SQLite log (FireDAC) and a
.NET 8 API that answers with an ACK; those two parts are planned, not built.

> Looking for the AI-agent contribution guide? See [`AGENTS.md`](./AGENTS.md).
> Third-party credit lives in [`NOTICE.md`](./NOTICE.md).

**Status: parser and one form done (reduced scope, 16 Dec 2026).** The parser
and the VCL form are built in the Delphi IDE, and the DUnitX suite (186 tests)
ran green with no leak report. The SQLite log, the .NET API and the REST
client are not built yet: they are marked "next" in the roadmap. The sections
below describe the full design; the roadmap shows what exists.

---

## Table of contents

1. [What this is, and what it is not](#what-this-is-and-what-it-is-not)
2. [Tech stack](#tech-stack)
3. [Features](#features)
4. [High-level architecture](#high-level-architecture)
5. [Sequence diagrams](#sequence-diagrams)
6. [Getting started](#getting-started)
7. [Project structure](#project-structure)
8. [Commands](#commands)
9. [Database](#database)
10. [Testing](#testing)
11. [Demo script](#demo-script)
12. [Roadmap](#roadmap)
13. [Credits](#credits)
14. [License](#license)

---

## What this is, and what it is not

- It **is** a way to learn Object Pascal, the RAD Studio workflow and manual
  memory management by porting something real. FireDAC is planned.
- It **is** meant to grow into a small example of putting a stable REST API in
  front of Delphi code (planned, not built).
- It is **not** production software, and it is not built from scratch. The
  parser logic follows the Efferent library and each ported unit says so in
  its header.
- Delphi already has HL7 libraries. This project does not try to compete with
  them.
- Medical-device quality practice (requirements, risks, traceability, review
  checklist) is included as a lightweight awareness exercise. The project is
  not certified and not a medical device.

---

## Tech stack

| Layer          | Choice                                                              |
| -------------- | ------------------------------------------------------------------- |
| Language       | Object Pascal (Delphi 13, Community Edition)                        |
| UI             | VCL                                                                 |
| Database       | SQLite through FireDAC (planned)                                    |
| Parser         | Port of Efferent HL7-V2 (C#, MIT)                                   |
| REST client    | Delphi `REST.Client` / `System.Net.HttpClient`, `System.JSON` (planned) |
| API            | .NET 8 minimal API (C#) (planned)                                   |
| Tests          | DUnitX (Delphi), xUnit (API, only if time allows)                   |
| Leak checking  | `ReportMemoryLeaksOnShutdown` (built-in FastMM)                     |
| Source control | Git, GitHub                                                         |

The Community Edition licence is fine for learning and a public demo. Do not
use it for client work.

---

## Features

### Core flow

- Paste an ADT message into the VCL form and see it as a tree of segments,
  fields, components and sub-components.
- Read and write values by path, for example `PID.5.1`, including repeated
  segments and repeated fields.
- Serialize the message back to text. A parsed message that was not changed
  must round-trip to identical text.
- Log every message and its patient in SQLite. *(next, not built)*
- Send the patient to the .NET API and show the ACK, or the error. *(next,
  not built)*

What the form does today: paste or load a message, parse it, see the tree, a
summary of `MSH.9`, `MSH.10`, `PID.3`, `PID.5` and `PID.7`, a path lookup, and
a label that says whether the message writes back identically. Two invented
samples are in `samples/` (an ADT^A01 and a pharmacy RDE^O11).

### Planned safeguards

These are plans, not features of the current build. Only exact `PID.5`
reading is implemented and tested today:

- **Exact storage.** PID.5 family name is stored exactly as received, with no
  trimming or truncation.
- **No double processing.** The message control id (`MSH.10`) is unique in
  the log, so the same message is not processed twice.
- **Atomic logging.** A message and its patient are written in one
  transaction, so a failure cannot leave one without the other.
- **No lost messages.** A failed send keeps the message in the log with its
  error.
- **Correct ACK.** The ACK code (`AA`, `AE`, `AR`) comes from the API
  response, never assumed.

### Message path

```
raw text ─► parse ─► tree view
              │
              ├─► SQLite (messages + patients, one transaction)
              │
              └─► POST /api/adt ─► ACK ─► shown in the form
```

---

## High-level architecture

Four parts, one direction of dependency. The parser knows nothing about the
UI, the database or the network. Built today: `Core` and the form in `App`.
`Data`, `Client` and the API are planned.

```
┌──────────────────────────────────────────────────────────────┐
│  VCL app (src/App)                                           │
│  paste box · tree view · log grid · send button              │
│        │                  │                    │             │
│        ▼                  ▼                    ▼             │
│  ┌───────────┐     ┌─────────────┐      ┌─────────────┐      │
│  │ Core      │     │ Data        │      │ Client      │      │
│  │ HL7 parser│     │ FireDAC +   │      │ REST client │      │
│  │ (no VCL)  │     │ SQLite      │      │ + JSON      │      │
│  └───────────┘     └─────────────┘      └──────┬──────┘      │
└────────────────────────────────────────────────┼─────────────┘
                                                 │ HTTP + JSON
                                                 ▼
                                      ┌─────────────────────┐
                                      │ .NET 8 minimal API  │
                                      │ (api/)  returns ACK │
                                      └─────────────────────┘
```

Rules (see `AGENTS.md` for the full list):

- `src/Core` has no VCL, FireDAC or network units in its `uses` clause.
- Forms wire things together. They hold no parsing, SQL or HTTP logic.
- All SQL is parameterized and lives in `src/Data`.
- The API is the only thing the client talks to. It is the seam where legacy
  code can later be replaced behind a stable contract (strangler fig).

---

## Sequence diagrams

These show the intended behaviour. They are the design, not a record of what
already works.

### 1. Parse and inspect a message

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant Form as Main form
    participant P as THL7Message (Core)

    User->>Form: Paste ADT^A01 text
    Form->>P: Create, then ParseMessage(text)
    alt malformed
        P-->>Form: raise EHL7Exception
        Form-->>User: Show error, nothing stored
    else valid
        P-->>Form: segments / fields / components
        Form-->>User: Fill tree view
        User->>Form: Ask for PID.5.1
        Form->>P: GetValue('PID.5.1')
        P-->>Form: 'Doe'
    end
    Form->>P: Free (try/finally)
```

### 2. Log a message and its patient

```mermaid
sequenceDiagram
    autonumber
    participant Form as Main form
    participant Repo as TMessageLog (Data)
    participant DB as SQLite

    Form->>Repo: Save(message, patient)
    Repo->>DB: StartTransaction
    Repo->>DB: INSERT INTO messages (:control_id, :raw, ...)
    alt duplicate control id
        DB-->>Repo: constraint error
        Repo->>DB: Rollback
        Repo-->>Form: raise EDuplicateMessage
    else ok
        Repo->>DB: INSERT INTO patients (:message_id, :family, ...)
        Repo->>DB: Commit
        Repo-->>Form: message id
    end
```

### 3. Send the patient to the API

```mermaid
sequenceDiagram
    autonumber
    participant Form as Main form
    participant C as TBridgeClient (Client)
    participant API as .NET 8 API

    Form->>C: Send(patient JSON)
    C->>API: POST /api/adt
    alt 200 OK
        API-->>C: { ackCode: "AA", controlId }
        C-->>Form: ACK
        Form->>Form: Update log row with ACK
    else 4xx / 5xx / no connection
        API-->>C: { ackCode: "AE", text }
        C-->>Form: raise EBridgeError
        Form->>Form: Keep message, store the error
    end
```

---

## Getting started

### Prerequisites

- Windows 10 or 11
- [Delphi 13 Community Edition](https://www.embarcadero.com/products/delphi/starter/free-download)
  (free, needs an Embarcadero account)
- .NET SDK, for the API (the project targets `net8.0`)
- Git

### 1. Clone

```bash
git clone https://github.com/wajahat145/HL7Bridge.git
cd HL7Bridge
```

### 2. Build the Delphi app

Open `src/App/HL7Bridge.dproj` in RAD Studio and build for Win32 Debug
(Shift+F9), then run it. To build and run the tests, open
`tests/HL7BridgeTests.dproj` the same way (Win64 Debug).

### 3. Run the API

Not built yet. The `api/` folder is a placeholder.

### 4. Try it

Press **Load file...** and pick
[`samples/adt-a01.hl7`](./samples/adt-a01.hl7) or
[`samples/rde-o11-pharmacy.hl7`](./samples/rde-o11-pharmacy.hl7), then
**Parse**. Both samples use invented data. See the demo script below.

> HL7 v2 separates segments with a carriage return (`\r`), not a line feed.
> `.gitattributes` marks `*.hl7` as `-text` so git never rewrites them. If an
> editor converts the line endings, parsing will see one long segment.

---

## Project structure

```
src/
├── Core/        Parser port: message, segment, field, component, encoding
├── Data/        planned: FireDAC connection, schema, message log (empty)
├── Client/      planned: REST client and JSON mapping (empty)
├── App/         VCL project, main form, message view and tree filler
└── Legacy/      planned: deliberately messy form, then its refactor (empty)
tests/           DUnitX project and test units
api/             planned: .NET 8 minimal API (empty)
samples/         Sample HL7 messages, invented data
docs/            Requirements and traceability (stubs)
```

### Where the C# classes went

| Efferent HL7-V2 (C#)               | HL7Bridge (Delphi)                  |
| ---------------------------------- | ----------------------------------- |
| `Message`                          | `THL7Message`                       |
| `Segment`                          | `THL7Segment`                       |
| `Field`                            | `THL7Field`                         |
| `Component`                        | `THL7Component`                     |
| `SubComponent`                     | `THL7SubComponent`                  |
| `MessageElement`                   | `THL7Element` (base class)          |
| `HL7Encoding`                      | `THL7Encoding`                      |
| `HL7Exception`                     | `EHL7Exception`                     |
| `MessageHelper`                    | `THL7MessageHelper` (parts only)    |
| `*Collection`                      | `TObjectList<T>` (owns its items)   |

`GetACK`, `GetNACK`, MLLP and the async writers are not ported. Each ported
unit lists its deliberate differences from upstream in its header comment.

---

## Commands

Delphi code is built in the RAD Studio IDE (Shift+F9). Delphi 13 Community
Edition does not support command line compiling, so there is no `msbuild`
step for the Delphi projects. After building, the test runner is a console exe:

```bash
# Delphi test runner, after building the test project in the IDE
# (DUnitX is precompiled for Win64 on this install, so the path may differ)
tests/Win64/Debug/HL7BridgeTests.exe

```

The .NET API does not exist yet, so there are no `dotnet` commands to run.

Run the DUnitX suite and start the app once with leak reporting on before
proposing a change.

---

## Database

Not built yet. SQLite through FireDAC is planned, with a small schema on purpose.

| Table      | Purpose                                                    |
| ---------- | ---------------------------------------------------------- |
| `messages` | Raw text, type, control id (unique), received time, ACK    |
| `patients` | Patient fields from PID, one row per message, FK to message |

- All statements use parameters (`ParamByName`). No SQL is built by joining
  strings, except in the `Legacy` form on purpose, before its refactor.
- A message and its patient are inserted in one transaction.
- One index, on the column the log is searched by. The reason and the query
  it speeds up go in a short SQL note in this README once it exists.

---

## Testing

- Framework: DUnitX.
- Current run: 186 tests, one fixture per class (encoding, exceptions,
  elements, field, segment, message, message view). They cover empty fields,
  escape characters, repetitions, path get/set, bad messages and the round
  trip.
- Every requirement in `docs/requirements.md` links to the test that checks
  it in `docs/traceability.md`.
- Rule: anything that ends up on a label or a bill gets a test first.
- Leaks: the app and the test runner both set `ReportMemoryLeaksOnShutdown`
  in debug builds. Both closed without a leak report on 16 Dec 2026.

---

## Demo script

About two minutes. All sample data is invented. Say plainly that this is a
learning port of Efferent's C# parser, not production software.

1. **Open (15 s).** Start the app. "This is a Delphi port of an open-source C#
   HL7 v2 parser, with credit to Efferent in `NOTICE.md`. I wrote the Delphi
   classes myself, one at a time, and tested each one."
2. **Load and parse (30 s).** Press **Load file...** and pick
   `samples/adt-a01.hl7`, then **Parse**. Point at the tree: segment, field,
   component. "`PID.5` is the patient name, `PID.3` the id, `MSH.10` the
   control id." Point at the summary panel, then at the status line: "The
   message writes back to identical text."
3. **Read by path (20 s).** In the path box type `PID.5.2` and press **Read**.
   "Paths are 1-based like the HL7 spec. Delphi strings are 1-based but its
   lists and arrays are 0-based, so the code converts in a few commented
   places."
4. **Second message (20 s).** Load `samples/rde-o11-pharmacy.hl7` and parse it.
   "Same parser, a pharmacy order, `RDE^O11`."
5. **Bad input (15 s).** Clear the box, type `PID|1||123`, press **Parse**.
   "Not starting with `MSH` raises `EHL7Exception`. Nothing is shown and
   nothing is stored."
6. **Close (20 s).** Show the test run: "One fixture per class, every
   requirement is mapped to a test in `docs/traceability.md`. The runner
   reports leaks, and it closes clean." Then close the app and say what the
   leak report showed.

If asked what is missing: the SQLite log, the .NET API with the ACK, and the
legacy-form refactor are next. They are not built.

---

## Roadmap

| Day | Work | Status |
| --- | ---- | ------ |
| 0   | Repo, README, AGENTS, licence and credit | done |
| 1   | Install Delphi, hello VCL form | done |
| 2   | Port model classes, parse an ADT^A01 | done |
| 3   | Path access, set, serialize, escapes, tests (milestone 1) | done, 186 tests green |
| 4   | VCL form, tree view | done. FireDAC SQLite log: next |
| 5   | Legacy-style form, then refactor | next |
| 6   | Leak hunt and debugger tour | next. Leak reporting is on; the app and the test runner both closed without a report |
| 7   | .NET 8 API and Delphi REST client (milestone 2) | next |
| 8   | Quality docs and pharmacy glossary | partly: requirements and traceability stubs, one pharmacy sample |
| 9   | README polish, screenshots, demo | demo script written; no screenshots planned |
| 10  | Buffer, optional MLLP listener with Indy | not planned |

---

## Credits

- **Efferent, Inc.** wrote the HL7-V2 library this parser is ported from
  (MIT): <https://github.com/Efferent-Health/HL7-V2>

The full notice is in [`NOTICE.md`](./NOTICE.md).

---

## License

MIT. See [`LICENSE`](./LICENSE). The original copyright notice from Efferent,
Inc. is kept as the licence requires.
