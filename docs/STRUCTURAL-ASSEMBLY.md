# Explicit structural assembly subset

Use the shared exact fhircore candidate model handle. The API constructs an explicit synthetic R resource list without calling an external validator or transforming between versions.

```r
m <- build_core_model("local/extracted/package", "4.0.1",
  candidate_sha = "f6ba4d1fa2f8c6d10eb9d6bae46d33879b669fb8")
build_structural(m, list(resourceType="Observation", id="DEMO-O",
  status="final", code=list(text="Synthetic only"),
  component=list(list(code=list(text="Synthetic component"), valueInteger=1L))))
```

Scope: six explicit synthetic resource types (Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport), R4 and R5 independently. The exact resource snapshot governs top-level and nested BackboneElement paths, min/max, choices, primitive type, and Reference base target profile metadata. Types id/string/code/uri/boolean/integer/positiveInt/unsignedInt/decimal/date/dateTime use narrow lexical/structural gates. Complex adapters support only explicit minimal Coding, CodeableConcept, HumanName, Identifier, Quantity, Period and Reference members; they are not full datatype structures. Unsupported extensions, nested complex types, arbitrary URLs in literal input, unsupported targets, extra fields and conflicting choices reject rather than silently copy/drop. Strict=FALSE yields a rejection diagnostic and no output resource; it is not permissive conversion.

Status gates use small official base code sets: [R4 Encounter](https://hl7.org/fhir/R4/codesystem-encounter-status.html), [R5 Encounter](https://hl7.org/fhir/R5/codesystem-encounter-status.html), [R5 Observation](https://hl7.org/fhir/R5/codesystem-observation-status.html), [R4 DiagnosticReport](https://hl7.org/fhir/R4/codesystem-diagnostic-report-status.html), [R5 DiagnosticReport](https://hl7.org/fhir/R5/codesystem-diagnostic-report-status.html). They do not establish complete terminology/profile conformance; the output explicitly records unexamined ValueSet bindings, invariants, profiles and reference resolution. Decimal precision not guaranteed for R numeric values. No Composition/documents, Binary, Parameters, Bundle, security/signatures or clinical validation. No input other than controlled synthetic fixtures. Official fixture provenance and independent base/profile validation remain future work. Do not use this as clinical or institutional acceptance criterion.
