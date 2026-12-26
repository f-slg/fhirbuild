# Native ER7 parser experiment

This standalone dependency-free Rust crate is a deliberately narrow trial of
the first milestone of [ADR-001](../../docs/ADR-001-hl7v2-r4-r6.md).
It parses a bounded UTF-8 or ASCII ER7 message (and an optional complete MLLP
frame), not a clinical conversion pipeline.

- Retains MSH-1/MSH-2, dynamic field/component/repetition/escape/subcomponent
  delimiters; one-based HL7 field numbering.
- Distinguishes absent fields, empty atom, explicit null lexeme and original
  text lexeme with decoded common separator escapes (F/S/R/T/E).
- Retains lexical decimal values, detects MSH-9 message/trigger and MSH-12
  version. Parsing metadata does not validate message semantics or approve
  an event.
- Supports ASCII or explicitly declared UNICODE UTF-8 (MSH-18); other
  encodings, alternative-character-set escapes, hex, formatting,
  truncation character and unknown escapes are rejected.
- Configurable message/segment/field/repetition/component/subcomponent
  limits. Structured errors carry only code and positions, not payload. The parsed IR
  intentionally retains source content and must not be printed or logged for real patient data.
- CR and CRLF accepted. LF-only, embedded controls, invalid delimiters,
  malformed frames, and a second MSH are rejected.
- No network, logs, server connection, message ACKs, bulk MLLP streaming,
  interpretation of coded values or FHIR output. The synthetic use cases
  identify ADT^A01 and ORU^R01 but do not implement conversion; the future
  semantic layer must reject unsupported events and explicitly report unmapped
  fields. R and Rust parity is planned, not proven.

Run: `cargo test --manifest-path rust/er7/Cargo.toml`. CI compiles in a
single Linux lane, no uploaded artifacts. Native bindings or stable release
are deliberately deferred until parser, semantic mapper and tested IR
contract are established.

## Next synthetic mapping fixture

| Event | Source inputs | Candidate R4 resources/targets | Required review |
|--|--|--|--|
| ADT^A01 (2.5.1) | PID-3, PID-5, PID-7, PID-8, PV1-2 | Patient.identifier, name, birthDate, gender; Encounter.class + subject | No status/identity/type inference. PID-7 null in test fixture is not an invented date. Verify source identity authority, PV1 class, status and required values using version-specific map. Reject if a required entry is missing. |
| ORU^R01 (2.5.1) | PID-3, OBR-4, OBX-2/3/5/6/11 | Patient identifier, DiagnosticReport.code, Observation.code, value[x] and status | Retain decimal 72.00 lexeme when numeric. Verify code systems and status vocabulary; resolve subject and report-result references. Explicit diagnostics for every unmapped field. |

These are proposed fixture expectations, not executable maps or validated
FHIR resources. R6 requires its own adapter and snapshot-specific gate.
