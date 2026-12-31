# Versioned construction experiment: R4 and R5

No automatic downloads. The caller supplies the exact original official core tarball from their local authorized library. The prototype locks the exact archive SHA-256 measured by the fhircore model inventory research. The checksum establishes byte-level equality with that observed archive; it is not an independent publisher signature. The API copies it locally, verifies hash prior to extraction, extracts just package.json and known base StructureDefinitions for the chosen resource and CodeableConcept, checks package identity and definition version/canonical/derivation, and reads the official snapshot. Only Patient/Observation are enabled for this milestone.

| Release | Package | SHA256 |
|---|---|---|
| R4 4.0.1 | hl7.fhir.r4.core | b090bf929e1f665cf2c91583720849695bc38d2892a7c5037c56cb00817fb091 |
| R5 5.0.0 | hl7.fhir.r5.core | 74b27cd1bfce9e80eaceac431edf230b0945a443564fbf5512f82e5fa50a80d4 |

```r
library(fhirbuild)
build_versioned("Patient", list(id = "DEMO-P", active = TRUE),
  version = "4.0.1", model_archive = "local/hl7.fhir.r4.core-4.0.1.tgz")
```

Actual official StructureDefinition controls top-level field names, required elements, choice types and cardinality independently by release. Only explicit types id, string, code, boolean, integer, date (full dates) and text-only CodeableConcept are admitted. Observation.valueAttachment is recognized by the R5 snapshot but rejected as unsupported complex type, and rejected as an unknown element by R4. No arbitrary nested lists, implicit clinical values, coercion, patient data or profile validation; required terminology bindings, FHIRPath invariants, slicing, extensions, references, profile and target validation remain separate. The output is an R resource list; serialization precision and version-specific JSON adapters not yet guaranteed. FHIR R2/R3/R4B/R6 and other resources not supported by this experimental API. Existing fhirviews-based R4 row-construction API and fhircore model inventory remain distinct.

CI obtains the exact package archives in a setup step using the official package registry and independently verifies locked hashes. API itself uses only local bytes. No stored package archives or large artifacts. Official comparison: https://hl7.org/fhir/R5/observation.html .
