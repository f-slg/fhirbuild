# Synthetic native ADT → FHIR R4 prototype (not clinical use)

This branch builds the earlier Rust tokenizer plus a distinct semantic module. It supports only HL7 v2.5.1 synthetic ADT A01 (inpatient) and A04 (outpatient registration), with exact segment sequence MSH/EVN/PID/PV1. It emits a JSON envelope containing an R4 4.0.1 **collection** Bundle (Patient + Encounter), not a FHIR messaging Bundle or transaction. No upload, network, database, or real identifiers. All identifier systems use example.invalid, source IDs must start DEMO-, sender/receiver DEMO and processing T. This is not de-identification: never provide real patient messages. Direct IDs are safe only in this reserved synthetic namespace.

```sh
cargo build --manifest-path rust/er7/Cargo.toml
python3 rust/er7/tests/adt_cli.py rust/er7/target/debug/fhirbuild-er7
# One CR-terminated synthetic ER7 message from stdin:
rust/er7/target/debug/fhirbuild-er7 < demo.hl7
```

A caller can invoke the same executable from R via system2 and read the JSON with jsonlite; R binding/parity are not implemented. Exit 2 plus redacted structured JSON on stderr for errors; no partial bundle. The strict interface rejects unknown events, versions, extra segments, all nonempty unmapped fields or components, repeats, explicit null, invalid dates, classes and gender. Omitted optional fields remain omitted. Input limits apply before mapping. Relative reference resolves through Patient fullUrl; deterministic IDs are explicitly supplied synthetic identifiers, not hashes of personal data.

| Source | Target / policy |
|---|---|
| PID-3 single CX, DEMO authority MR | Patient.identifier/id |
| PID-5 single family/given starting Demo, optional | Patient.name |
| PID-7 date-only Gregorian, optional | Patient.birthDate |
| PID-8 M/F/O/U, optional | Patient.gender |
| PV1-19 single CX, DEMO authority VN | Encounter.identifier/id |
| PV1-2 I with A01 / O with A04 | Encounter.class IMP / AMB |
| MSH-9 A01/A04 | Encounter.status in-progress / planned (event mapping) |
| MSH transport, EVN date, PID/PV1 set IDs | Explicitly recorded as administrative metadata not mapped |
| Other populated input | Reject, no silent dropping |

Reference: HL7 FHIR v2 mapping IG R4-based ConceptMaps [event status](https://build.fhir.org/ig/HL7/v2-to-fhir/ConceptMap-table-hl70003-to-encounter-status.html), [PV1](https://build.fhir.org/ig/HL7/v2-to-fhir/ConceptMap-segment-pv1-to-encounter.html). This prototype is a deliberately narrower local synthetic contract, not a full normative HL7 v2 profile nor IG conformance assertion. Base R4 official validator/HAPI and R-facing parity still required. ORU Observation next requires explicit OBX status/LOINC/UCUM mapping, preserved precision and no inferred units or effective times. R6 6.0.0-snapshot1 requires independent mapping and validator, not a relabel. See ADR-001 (compat branch).
