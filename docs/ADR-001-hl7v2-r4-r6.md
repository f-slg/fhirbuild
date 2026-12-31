# ADR-001 — Native HL7 v2 input and versioned FHIR construction

**Status:** proposed; design only. No HL7 v2 or R6 conversion is implemented
by the current R4 compatibility branch. No automatic submission or clinical
production claim.

## Context and standards

HL7 v2 messages require parsing, event-specific semantic transformation,
terminology, identifiers and profile validation, not just JSON construction.
The official [HL7 v2-to-FHIR IG](https://build.fhir.org/ig/HL7/v2-to-fhir/index.html)
is STU 1, package `hl7.fhir.uv.v2mappings#1.0.0`, built on FHIR
**4.0.1**. The cited continuous build is mutable; pin the published package
or exact source commit and SHA-256 of every distributed mapping artifact
before any reproducible run. The mapping covers messages, segments, datatypes,
vocabularies and contextual conditions; it is not a universal v2 converter.

R6 is presently the [September 2026 6.0.0-snapshot1 full ballot](https://hl7.org/fhir/6.0.0-snapshot1/),
not a stable successor. A proposed experimental R6 adapter must pin
`hl7.fhir.r6.core#6.0.0-snapshot1`, its artifact hash and validation-tool
version. Never send an R6 object to an R4 server or infer that an R4 map
works against R6. The 143-type runtime capability contract remains for R4;
R6 gets its own explicitly versioned capability report and fixtures.

## Decision

Maintain a write-free conversion API and separate transport/serialization
from semantic mapping:

1. A Rust ER7 tokenizer/parser with a small, bounded intermediate
   representation (IR) and an R reference parser for parity; no network or
   server credentials in this module. MLLP framing is optional and separate
   from parsing. Rust first targets an opt-in command line protocol with
   versioned JSON IR to de-risk cross-platform build/distribution, then
   consider native R bindings via extendr if parity and profiles justify it.
   The default pure-R route remains available. No downloaded binaries or
   execution of untrusted rules.
2. Versioned event/segment/datatype metadata and mapping rules shared
   by Rust and R; explicit MSH field delimiter, encoding characters,
   field repetition, component/subcomponent separators, escaped separators,
   segment terminators, charset (MSH-18), omitted/empty/null distinctions
   and original lexical text. Detect unsupported characters and syntax.
3. Version-specific semantic planner validates declared v2 version (MSH-12),
   message and trigger (MSH-9), cardinalities and required fields against
   supported event profiles. Emit explicit mapping operations, no guessed
   patient identity, diagnoses, values, units or terminology. Unknown events
   fail; unknown fields are rejected or reported as explicitly unmapped
   with segment/field position and reason, never silently ignored.
4. R4 constructor adapter uses the public fhirviews engine and fhirbuild graph.
   R6 adapter is isolated, derived from the pinned R6 structure metadata;
   both consume the same IR but independent maps. Confirm no dependency cycle:
   graph output can be consumed by fhiretl; orchestration is separate.
5. Optional external validation is against a caller-selected/pinned profile
   and offline/isolated terminology where possible. Return OperationOutcome
   and manifest of mapped/rejected/unmapped items; never automatically transmit.

## Acceptance milestones

| Phase | Minimum deliverable | Evidence and gate |
|--|--|--|
| A: ER7 lexer and framing experiment | `rust/er7` std-only parser/typed IR; bounded byte message, segment count, field/repetition depth; MSH special numbering, delimiter discovery, common escapes, CR/CRLF; safe MLLP buffer/framing | Unit tests use synthetic fixtures; malformed and oversize, unknown delimiter/escape, unsupported charset, repeated PID/OBX fields, truncated MLLP, missing MSH/version. cargo test and R reference parity; no universal parser claim. |
| B: R4 ADT pilot | Start with version-declared ADT^A01 using synthetic MSH/PID/PV1; explicit Patient and Encounter resource ids and references, required status/class via reviewed mapping rules; no real admission records | Compare against fixed HL7 v2-to-FHIR IG package maps, expected graph, HAPI/HL7 R4 validator and negative fixtures (missing id, unsupported trigger, unknown fields, duplicate identity, unresolved reference). |
| C: R4 ORU pilot | ORU^R01 with MSH/PID/OBR/OBX and synthetic observations; explicit LOINC/UCUM coding where present, numeric/string value choices, repetitions, abnormal flags and status mappings; unrecognized values rejected/reported | Check DiagnosticReport/Observation relationships, result value format, decimal scale, unit and terminology evidence; validator OperationOutcome; test missing required fields and no clinical inference. |
| D: R6 snapshot | Separate adapter for the same narrowly scoped ADT/ORU IR; map only reviewed elements present in R6 6.0.0-snapshot1; loss and semantic diff reports across versions | Pinned R6 structure definitions and validator prove output; compare element paths, cardinalities, terminology and references; stop on unmapped mandatory field. Do not call R6 generally supported. |
| E: portability and scaling | Native Rust versus R parse/mapping parity on identical synthetic inputs, explicit bounded memory and timeout controls, streaming frames without implicit network; evaluate Linux/macOS/Windows, large fixtures, no automatic uploads | Measure bytes/s, peak RSS, allocations, exact IR/graph/output equivalence, mapped/rejected/unmapped counts per version; repeat at 1K/10K/100K synthetic records and publish versioned results with hardware and toolchain. |

A minimal proposed Rust public interface is `parse_er7(bytes, limits) -> Result<ParsedMessage, ParseError>`;
semantic mapping is independent and returns `MappingPlan` plus diagnostics.
The top-level R API can expose `build_v2_parse()`, `build_v2_plan(target_version=...)`
and `build_v2_convert()` only when each tested phase is ready. Explicit caller
approval is required for processing sensitive real records or invoking a
remote validator. Never publish raw HL7 messages, source identifiers or token
material in logs, issue trackers or CI.

## Tradeoffs and open issues

A Rust lexer can reduce per-message overhead, but speed cannot compensate
for incorrect escapes, identifiers, timestamps, coded values or lost fields.
Benchmark only identical semantics. Establish fixtures and mapping contracts
in pure R first or alongside Rust. Use conservative resource limits and
structured errors without payload fragments; profile-specific required
fields must never be fabricated. Preserve lossless source only in an
authorized local context. Keep R4 production-readiness independent of the
experimental R6 ballot. Validate all future claims against pinned standards,
actual tests and independently reproduced output.
