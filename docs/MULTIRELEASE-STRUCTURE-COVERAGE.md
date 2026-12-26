# Multi-release structural assembly coverage

Same central fhircore exact candidate f365f960561363510bad85a16ceb0d94a03050cb. No schema duplication. Each version's pinned official base resource snapshot controls field existence, types and cardinality. Additional releases have deliberately narrower **Patient/Observation only** field gates; all known but unsupported fields or datatypes reject. No generic construction claim.

| Exact release | Structural subset fixtures | Distinct tested gates |
|---|---|---|
| DSTU1 0.0.82 | No constructor; separate restricted historical Patient inspector | Original pinned Profile, not StructureDefinition; legacy primitives only |
| DSTU2 1.0.2 | Patient, Observation | comments string; no valueBoolean; corrected not permitted in original status set; known Attachment explicitly unsupported |
| STU3 3.0.2 | Patient, Observation | comment singular; boolean choice, no integer choice; corrected status |
| R4 4.0.1 | Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport | Existing verified limited nested structural subset |
| R4B 4.3.0 | Patient, Observation | integer/boolean choices; legacy comment absent; Attachment and organizer absent |
| R5 5.0.0 | Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport | Existing verified limited nested structural subset |
| R6 6.0.0-snapshot1 | Patient, Observation | organizer/statusReason and in-process status; experimental ballot snapshot only |

The additional Patient gate supports id, active, gender, birthDate only; Observation gate supports explicit id, status, code text-only, and listed version-specific fields. It rejects legacy References, nested backbone/complex shapes, and other resources rather than assume R4 semantics. The R4/R5 six-resource lane remains separate; 776 resource/version pairs are **model introspection**, not all constructible. No profile, invariant, clinical or full terminology validation. No external validator, live server, real data or inter-version mapping. No FHIR release label is silently rewritten.

Official sources: [DSTU2 Observation](https://hl7.org/fhir/DSTU2/observation.html) and [status](https://hl7.org/fhir/DSTU2/valueset-observation-status.html); [STU3 Observation](https://hl7.org/fhir/STU3/observation.html) and [status](https://hl7.org/fhir/STU3/codesystem-observation-status.html); [R4B Observation](https://hl7.org/fhir/R4B/observation.html); [R6 snapshot Observation](https://hl7.org/fhir/6.0.0-snapshot1/observation.html) and [status](https://hl7.org/fhir/6.0.0-snapshot1/codesystem-observation-status.html). Exact archive/manifest independently verified in CI.
