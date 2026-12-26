# Technical roadmap / Hoja de ruta técnica

The milestones below are work items, not completed functionality. Each
claim must be tied to a version, source commit, public synthetic fixtures and
a reproducible test report.

## 0.1 — local graph baseline

- [x] Public fhirviews constructor contract; no dependency on an unmerged branch.
- [x] Explicit column, constant and reference mapping.
- [x] Cross-table type/id uniqueness, literal-reference manifest and closed graph policy.
- [x] Local NDJSON and deterministic collection/PUT transaction previews.
- [x] Synthetic fixtures, unit tests, minimal CI and bilingual developer documentation.
- [ ] Run R CMD check and all tests on each declared platform.
- [ ] Independently review Bundle and reference behavior, including versioned/contained
  references, relative resolution and limits of structural validation.
- [ ] Release only on verified checks.

## 0.2 — reproducible construction specification

- Versioned JSON/YAML mapping schema, deterministic hashes and portable manifests.
  Reject invalid paths, unsupported casts and ambiguous identity mappings.
- Ordering and integrity across resources, explicit external references and
  separate contained/URN handling; test missing targets, collisions and cycles.
- Explicit provenance and per-row diagnostics designed to never log clinical values
  by default.
- Document when grouping, list columns and source key normalization can be applied.

## 0.3 — profile-aware validation

- Validate base R4 and selected implementation-guide profiles against isolated HAPI
  or the HL7 Validator with pinned versions. No implicit external service access.
- Synthetic cases for negative invariants, terminology/version differences and
  reference targets; produce machine-readable OperationOutcome artifacts.
- Independent pilot using a different server and reviewed synthetic dataset.

## 0.4 — bounded scalability and integration

- Stable mapping API and deterministic chunk processing independent of row order
  where identity generation is explicitly configured.
- Streaming/LRU strategies and controlled memory; compare reproducible throughput,
  peak memory, output equivalence and rejected rows with equivalent inputs.
- Separate write plans from execution. Conditional requests and transactions
  need replay/integrity tests, explicit authorization and profile-specific validation.
- Interoperate with fhiretl via a documented versioned contract, no circular
  dependencies. Keep fhirviews views and existing APIs intact.

## International competitiveness

Compare construction-focused workflows (including template/mapping-based tools such
as Microsoft FHIR Converter) with clearly specified scope, not generic claims
about analytic engines. Include round trips against independent validators,
reference semantics, reproducibility and deployment burden. Extend resource
coverage only after fhirviews publishes corresponding verified support; do not
claim 143 resource profiles from the unmerged development branch.

Standards: [HL7 FHIR R4](https://hl7.org/fhir/R4/), [Bundle](https://hl7.org/fhir/R4/bundle.html),
[References](https://hl7.org/fhir/R4/references.html), [FHIR validation](https://hl7.org/fhir/R4/validation.html).
