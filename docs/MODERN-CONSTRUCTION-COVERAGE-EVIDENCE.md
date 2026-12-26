# Actual per-resource/version structural and row construction coverage (synthetic)

Exact tested runtime integrated candidate aaf806d2fed32e33661aeb9c75aa7b5ccb1df7a3, shared core 05c2a73b8d82678a2fbaabf9ca66baee63d4e351, upstream R4 row engine 672ada20e29a878cd34ea05a5efcc4d6674c1f09. QA code commit b4ddedd32782cbaa8079dc42dbba6cf60932db70. [CI run 51983465448, 6/6 success after R6 package-registry DNS retry](https://github.com/f-slg/fhirbuild/actions/runs/51983465448). Model archive hashes checked against exact central core table. No schema artifacts or data uploaded. Matrix is exact observed logged CSV, 776 unique resource/version pairs, 180,669 bytes, Git blob 989f96a98b1e12279cae4b1059c045515bca935b: [machine-readable coverage](evidence/modern-resource-construction-coverage.csv).

| Release | Actual structural ID-only accepted | Actual structural ID-only rejected | Structural API unsupported | Explicit positive synthetic structural fixture + unknown-field negative |
|---|---:|---:|---:|---:|
| DSTU2 | 1 | 1 | 92 | 2 |
| STU3 | 1 | 1 | 115 | 2 |
| R4 | 2 | 4 | 140 | 6 |
| R4B | 1 | 1 | 139 | 2 |
| R5 | 2 | 4 | 152 | 6 |
| R6 snapshot1 | 1 | 1 | 118 | 2 |
| **Total** | **8** | **12** | **756** | **20** |

Each concrete resource/version actually calls the structural assembler in strict=FALSE mode, checks model-derived immediate required paths, records rejection codes, and only claims tested explicit fixtures where those were run. ID-only acceptance is not complete clinical resource validity, even when immediate required count is zero. ID-only rejection can be evidence of required cardinality enforcement, not unsupported resource.

R4 actual fhirviews/fhirbuild path: all 143 row types probed using mapping → one synthetic source row → graph → collection serialization, and verified logical ID/type on success. **32 ID-only accepted, 111 correctly rejected at graph stage** (all 111 have at least one required immediate model element and all 32 accepted have zero such requirements; exception class recorded, not a clinical assertion). Separate richer linked row fixtures for Condition, Specimen, MedicationRequest and Flag executed together with Patient; all 4 references resolved locally. Bundle collection preview and Binary opaque CDA archive demonstrated; Parameters constructor explicitly rejected. None of these imply arbitrary nested or fully profile-valid construction. [Independent fhirviews all-row domain fixture exercise](https://github.com/f-slg/fhirviews/actions/runs/51982356761) covers actual upstream constructors in a separate QA branch and must not be conflated with this ID probe.

R6 remains a ballot snapshot. DSTU1 original Profile inspector is another independent legacy experiment, not one of the 776 modern model pairs. No production, HAPI/clinical validation, terminology, privacy or government readiness claim. The matrix is a gap inventory for prioritizing future actual typed clinical fixture mappings and independent validators, not a count of fully supported constructors.
