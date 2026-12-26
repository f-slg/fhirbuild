# Synthetic ORU R01 laboratory R4 subset (experimental)

Exact tested revision `f530325bebd900654fa0122cae7670571ce2b99c` from independently tested Windows R/Rust ADT bridge `b235239855e0c7a101f4dcd6d7298ef8d6f5812d`. [CI run 52004236107](https://github.com/f-slg/fhirbuild/actions/runs/52004236107), **2/2 jobs green**, Windows x86_64 MSVC/R4.6.2 UCRT and Linux x86_64/R4.6.2, exact core af19 and views8c5f. Runtime is isolated experimental code, no main, merge, release or submission.

## Actual evidence
- Both native CLI platforms: explicit `--oru-r4-v1` mode, three lexemes `12.50`, `9007199254740993.01`, `0` (test-only precision stress), exact raw envelope replay, Patient/Observation local identity and UCUM/code checks, synthetic ST text result, 24 explicit refusals. Default native ADT mode refuses ORU.
- Actual pinned R API: 123 ORU aggregate expectations on Windows, 129 on Linux, covering exact source bytes and digest, exact JSON decimal tokens, local reference, order/sub-ID identity, guarded fields, status/units, missing/unknown or duplicated source identities, scope, target, malformed transport, pin, stale answer, relabeled digest and changed decimal. Rejected messages emit no resource. No parsed/rounded R decimal resource is returned.
- Linux additional six official model assertions: exact R4 package SHA and manifest verified; all three emitted resources (Patient, two Observations with integer-valued quantity and text) accepted by the independent pinned local R4 structural inspector's explicit subset. Windows local model-dependent check intentionally skipped; Windows did actual native ORU R tests. High precision lexemes verified by wire checks, not asserted via rounded R model objects.
- Prior ADT/batch regression 100 synthetic messages: 75 accepted, 25 rejected on both; exact single/batch parity and replay, and all Windows pipe/timeout/hostile frame checks. Windows ordinary source package check **0 errors, 0 warnings, 0 notes**. No large benchmark or artifacts.

## Reviewed negotiated scope (not a transactional implementation)
Official [FHIR R4 Observation v2 mappings](https://hl7.org/fhir/R4/observation-mappings.html) identify OBX-3 as code, OBX-11 as status, PID-3 as subject, OBX-2/5/6 as value and a negotiated OBR/OBX combination when OBX-21 is unavailable. This adapter creates a collection preview, not the full messaging or DiagnosticReport transaction. The local synthetic contract accepts CR-terminated ASCII canonical delimiters, exact v2.5.1 ORU^R01^ORU_R01, one MSH/PID/OBR and 1–16 OBX, all controlled test identifiers and explicit status F. No escapes (even valid separator escapes) or repetition, MLLP, additional segments/clinical attributes, non-final statuses, arbitrary text, unit conversion, absent values or unknown fields. Explicit source fields:
- PID-3 DEMO local MR identifier -> Patient.id + explicitly local identifier namespace.
- OBR-3 local filler order ID; OBX-3 code and OBX-4 explicit unique local sub-ID -> negotiated Observation.identifier value and deterministic DEMO-prefixed SHA-256-derived FHIR logical ID. OBX-1 sequential set ID checked as position only, not identity. Duplicate sub-ID or resulting key rejects; nothing cross-call is resolved or merged; partner scope is the explicit fixed DEMO namespace.
- Numeric OBX-2 NM / OBX-3 2345-7^Glucose^LN / OBX-6 mg/dL^mg/dL^UCUM, based on the [LOINC 2345-7 actual term and example unit](https://loinc.org/2345-7/) and [UCUM specification](https://ucum.org/ucum). System URIs explicitly copied; bounded nonnegative up-to-18-digit decimal token retained verbatim (no exponents, leading zeros, range/clinical reasoning or rounding). This does not confirm specimen/analysis conditions from real patients.
- Local ST comment only: explicit DEMO-COMMENT^Demo comment^L, no unit, Demo-prefixed bounded ASCII text -> valueString with local example.invalid code-system namespace; not a real clinical code.
- OBX-11 F -> final; direct local subject reference to Patient. OBR-4 source order code retained in order context and omission ledger, not mapped to DiagnosticReport. MSH transport, positional IDs and other listed metadata not interpreted as clinical times, specimen or order state. Unknown fields refuse rather than silently dropping potentially clinical information.

## API
```r
# message is the documented synthetic canonical ER7 message; runner is a
# separately built, reviewed and trusted local executable.
result <- fhirbuild::build_hl7v2_oru(message, runner, runner_sha256)
result$bundle_json    # authoritative literal JSON; quantity precision retained
result$source_bytes   # original synthetic bytes
result$input_sha256
result$transport_metadata_not_mapped
```
The R layer reconstructs expected exact envelope from bounded canonical source independent of native parser, verifies **entire wire**, then parses transiently solely for graph/identity checks. It returns original source bytes and literal bundle JSON, not rounded R resource values. Caller-approved runner SHA mandatory on both platforms; Windows bounded direct processx pipe transport; Unix existing file-size limits; no untrusted binaries. See Windows bridge evidence for trust boundary, no process sandbox claim. No actual terminology service, FHIR profile/FHIRPath, clinical, government or deployment approval; no production data, external network in API, ACK, arbitrary ORU, ORU batch, R5/R6 conversion. LOINC/UCUM primary references document only the narrow reviewed code/unit; no redistributed terminology tables.
