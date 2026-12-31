# Integrated development candidate 0.2.0.9000 (unreleased)

This candidate is a descendant of verified compat PR #1 commit 0b63846e376386d972b1b949d51a46e2ad242637, through the versioned/DSTU1 branch 37bc31fb898b8dd1dda8e80871f39b80bf54bd5b. No previous experiment was merged or changed; main remains unchanged. Source imports were byte-for-byte checked by Git blob SHA. This is a candidate branch, not a release, and not suitable for clinical/government deployment.

## Integration and source resolution

| Feature | Exact source | Resolution |
|---|---|---|
| R4 tabular mapping, graph, bundle preview | compat PR1 0b63846e376386d972b1b949d51a46e2ad242637 | inherited APIs and tests |
| Versioned local schema, shared core, structural assembly, DSTU1 | 37bc31fb898b8dd1dda8e80871f39b80bf54bd5b | inherited; repin optional central fhircore to 05c2a73b8d82678a2fbaabf9ca66baee63d4e351; no parser duplication on shared path |
| Native ADT A01/A04 + opt-in R wrapper | ce6be1b8fb358c32d1896f0dbe0fac2a5865cd5d | copy hardened source/tests, not stale CDA-branch wrapper; exact input/runner hash, bounded local runner, source-field checks |
| CDA R2 synthetic opaque archive | 7951cfaf3add113490610ce494fa10167c8cbbaa | copy CDA-specific files only, including strict PI regression |
| Synthetic V3 ITI-44 Add | 93e49761b150c5c546cc78743dcaab5ba771dedf | copy distinct v3 API/tests, not older package metadata |
| DESCRIPTION/NAMESPACE | reconciled once | development 0.2.0.9000; stable fhirviews >=0.5.1, optional xml2/digest/fhircore; one export set |
| Rust dependency lock | [observed Cargo resolution](https://github.com/f-slg/fhirbuild/actions/runs/51978107244) | committed Cargo.lock; integrated CI builds with --locked |

All 24 imported feature files matched the source Git blob SHA at integration; code import is deterministic, not a reconstruction. Manifest: [FEATURE-SOURCES.tsv](FEATURE-SOURCES.tsv). Prior experimental CI workflows remain in their original branches; integrated candidate uses one dedicated two-lane workflow. No official model archives, historical Profile bytes or real records are committed. No network access in adapter APIs (CI setup obtains exact pinned public inputs only).

## Explicit coverage (not validation)

- R4 row construction: published fhirviews 0.5.1 fallback and exact draft fhirviews PR49 candidate 672ada20e29a878cd34ea05a5efcc4d6674c1f09; candidate reports 143 row types (19 upstream verified / 124 general), not all clinical profiles validated.
- Shared core resource introspection: 776 concrete resource-version pairs across DSTU2/STU3/R4/R4B/R5/R6 snapshot, prior central evidence; only R4/R5 specifically rechecked in integrated lane.
- Limited structural assembly: 6 types each R4/R5 (Patient/Observation/Encounter/Immunization/Organization/DiagnosticReport); narrower 2 types each DSTU2/STU3/R4B/R6 snapshot on previously tested branch. Not generic constructor or profile validation.
- Native v2: exact synthetic ADT A01/A04 only; no ORU or general v2 conversion, no live server.
- CDA R2: opaque exact-byte archival Binary + DocumentReference only, no Composition semantic conversion or signature verification/transfer.
- V3: synthetic ITI-44 PRPA_IN201301UV02 only, no registry update, identity merge, SOAP or clinical conformance.
- DSTU1: separate narrow primitive Patient payload inspector against original pinned Profile, not modern StructureDefinition or general construction.
- R6 snapshot is experimental and explicitly pinned; unsupported future releases reject.

The central comparison API `fhircore::core_model_diff()` is available from the pinned candidate independently; this package does not infer semantic mapping from differences. See feature-specific docs. Remaining gates include complete nested construction/terminology/profile/clinical validation, reference resolution across actual datasets, production identity, transport/ACK, privacy/security review, operational governance, and dependency restoration/audit. No real data.

## Integrated CI evidence

Tested exact integrated code commit `aaf806d2fed32e33661aeb9c75aa7b5ccb1df7a3`: [integrated CI run 51978471315](https://github.com/f-slg/fhirbuild/actions/runs/51978471315), both jobs succeeded on Linux R release. Both used exact central core 05c2a73b8d82678a2fbaabf9ca66baee63d4e351, locked native Cargo build, exact R4/R5 archives and exact DSTU1 Profile SHA. Native CLI 16 contract cases and tokenizer tests passed in each lane.

| Lane | Installed R assertions passed | Failed | Warnings | Intentional skips | R CMD check |
|---|---:|---:|---:|---:|---|
| CRAN fhirviews 0.5.1 + R4 core | 4,090 | 0 | 0 | 6 | 0 errors / 0 warnings / 0 notes |
| fhirviews candidate 672ada2 + R5 core | 4,361 | 0 | 0 | 1 | 0 errors / 0 warnings / 0 notes |

8,451 assertion executions across lanes (overlapping suites, not unique cases). Stable skips five candidate-specific tests; both lanes intentionally skip the separate additional-release structural suite, exercised previously in experimental CI. No clinical/profile validation involved. This run does not refresh earlier benchmark throughput, additional-release execution timings, or Windows/macOS native support. Historical source docs in this branch remain byte-identical imports; where they describe an earlier parser-only milestone, current integrated status here and R-HL7V2-API.md supersede it. The tokenizer logic remains dependency-free; the native CLI now uses locked SHA-256 dependencies and the R wrapper, while a native R binding remains unimplemented.
