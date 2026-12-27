# fhirbuild

[![R-CMD-check](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE.md)

**Build linked HL7 FHIR R4 resources from explicit tabular mappings, verify
their graph, and produce reproducible local interchange artifacts.**

[Español](README.es.md) · [Roadmap](ROADMAP.md)

> Development baseline on main (0.1.0.9000); separate proposed 0.2.0 release-preparation source documented below. Not a clinical production system, a
> certified FHIR validator, or a package published on CRAN. The baseline
> is deliberately limited to capabilities that can be verified.
> No automatic uploads or server writes.

## What makes it different?

The package is part of a modular R ecosystem:

| Component | Focus |
|--|--|
| [fhirviews](https://github.com/f-slg/fhirviews) | FHIR client, tabular analytics and SQL on FHIR ViewDefinitions; resource construction engine |
| **fhirbuild** | Cross-table resource construction, identity/link assurance and offline bundle preparation |
| [fhiretl](https://github.com/f-slg/fhiretl) | Data workflow orchestration, batch processing and operational provenance |

A SQL on FHIR view is a projection. It may discard information and is not a
reversible resource mapping. fhirbuild declares the construction mapping
separately. It uses the public constructor from fhirviews (CRAN 0.5.1 or
later); there is no duplicated FHIRPath engine or schema validator and no
dependency on an unreleased branch.

```mermaid
flowchart LR
  A["Tabular sources"] --> B["Explicit mappings"]
  B --> C["fhirviews R4 constructor"]
  C --> D["Identity and literal-reference graph"]
  D --> E["Manifest"]
  D --> F["NDJSON / offline Bundle"]
  F -. "External validation and review" .-> G["Receiving system"]
```

## Install the development source

```r
install.packages("fhirviews")
install.packages("remotes")
remotes::install_github("f-slg/fhirbuild")
```

## Quick start (synthetic data)

```r
library(fhirbuild)

patients <- build_source(
  data.frame(patient_id = "demo-p1"),
  build_mapping("Patient", fields = c(id = "patient_id"))
)

observations <- build_source(
  data.frame(observation_id = "demo-o1", patient_id = "demo-p1",
             weight = "72.00"),
  build_mapping("Observation",
    fields = c(
      id = "observation_id",
      "subject.reference" = "patient_id",
      "valueQuantity.value" = "weight"
    ),
    constants = list(
      status = "final",
      "code.coding[0].system" = "http://loinc.org",
      "code.coding[0].code" = "29463-7",
      "valueQuantity.unit" = "kg"
    ),
    references = c("subject.reference" = "Patient"))
)

graph <- build_graph(list(patients = patients, observations = observations))
build_manifest(graph)
build_bundle_json(graph, "collection", base_url = "https://example.invalid/fhir")
build_write(graph, "demo.ndjson") # new file only
```

The graph validates duplicate type/id identities and literal references
across tables. Input order is retained. Use
`reference_policy = "allow_external"` only when missing local or absolute
HTTP(S) targets are intentional; no external target is contacted.
Reference identifiers, contained/URN/versioned references, and clinical
invariants are outside this initial graph resolver.

For an explicitly reviewed offline transaction preview:

```r
build_bundle_json(graph, "transaction", base_url = "https://example.invalid/fhir")
```

For each non-empty Bundle, supply an explicit RESTful identity root; the
example uses a reserved non-resolving host. It produces unversioned fullUrls
so relative references resolve within the Bundle; the base is never contacted.

This is a preview of a FHIR R4 Bundle with PUT requests using client-assigned
logical ids, not a submission. PUT may replace existing resources on a live
server. Validate against the receiving server's profiles and authorization
rules, review the destination and write plan, and use a separate, authorized
deployment workflow.

## Release-preparation source (separate from main)

**Proposed version 0.2.0** is staged and tested, not published or submitted to CRAN.
The default branch above remains the initial 0.1.0.9000 API. Inspect the
[exact proposed source](https://github.com/f-slg/fhirbuild/tree/5daf912fe55df48e7f20b7c8cda103540d83495c),
[release preflight](https://github.com/f-slg/fhirbuild/blob/5daf912fe55df48e7f20b7c8cda103540d83495c/CRAN-PREFLIGHT.md), and
[final five-source freeze](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md) for the reproducible
versions, archive checksums, and dependencies. The frozen source tarball bundle
is linked in the freeze report (artifact retention is limited; preserve locally
if exact archive bytes are needed). The Git source pins are independently reusable.

The proposed stable source passed three Linux lanes
([51988157304](https://github.com/f-slg/fhirbuild/actions/runs/51988157304)):
release and devel R with published fhirviews 0.5.1 and staged fhircore 0.1.0
both returned R CMD check --as-cran 0 errors, warnings and notes; the third
used the unpublished fhirviews PR49 engine. Remote CRAN incoming checks were
disabled and optional external model/runner tests intentionally skipped when
inputs were absent. The final five-source freeze
([52006642444](https://github.com/f-slg/fhircore/actions/runs/52006642444))
also built and installed the same fhirbuild version with fhirviews 0.6.0
and fhircore 0.1.0 and verified synthetic R4/R5 integration in a no-egress
environment. This confirms exact source-pair compatibility, not current CRAN
availability or acceptance. Publication of upstream dependencies, remote incoming
checks, maintainer review and written FHIR name permission remain release gates.

Use an isolated R library; inspect source before installing:

```r
install.packages("remotes")
# Proposed source-pair, not published CRAN packages:
remotes::install_github("f-slg/fhirviews",
    ref = "364106e780db7719f5d8e84be09b21ceddd60be9", upgrade = "never")
remotes::install_github("f-slg/fhircore",
    ref = "af19c2e66c9910ada47d05b273dc464cea5b518f", upgrade = "never")
remotes::install_github("f-slg/fhirbuild",
    ref = "5daf912fe55df48e7f20b7c8cda103540d83495c", upgrade = "never")
library(fhirbuild)
build_capabilities() # inspect the actual installed engine, never assume 143
```

Alternatively, verify and install the frozen local source tarballs in dependency
order (views, core, build, ETL, stack), using the exact SHA-256 manifest in the
freeze report. The public graph example above also uses the proposed stable API.
It does not download models or execute remote transactions.

### Local model and operation payload (0.2.0 proposed source only)

Supply an independently obtained, trusted and already extracted official local
FHIR R4 model directory. The manifest pin below identifies the verified observed
4.0.1 base model package; the central fhircore provider checks exact local bytes
and API identity. No model download at runtime. The stable interface requires
the tested core 0.1.0 version, not a mutable development SHA.

```r
model <- build_core_model(
    "local/r4/package", "4.0.1", candidate_sha = NULL,
    expected_manifest =
      "sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245")
build_core_catalog(model)
build_core_elements(model, "Observation")
result <- build_structural(model, list(resourceType = "Patient",
    id = "DEMO-P", active = TRUE, birthDate = "2000-02-29"))
result$resource
result$diagnostics

params <- build_parameters(model, list(
    list(name = "demo", valueString = "Synthetic example"),
    list(name = "count", valueInteger = 2L),
    list(name = "parts", part = list(list(name = "active", valueBoolean = TRUE)))
))
params$json
params$diagnostics
```

Parameters is a distinct bounded operation payload: seven explicit primitive
choices, one nested part level and a narrow embedded-resource subset. It
requires one payload per named parameter and checks size/count, but neither
implements arbitrary OperationDefinition contracts nor executes operations.
The proposed graph also resolves historical literal references only against
the exact supplied meta.versionId; a bare logical id is not proof of historical
identity. Default closed policy rejects unresolved targets.

## Development coverage and independent evidence

The following are **separate tested branches**, not features of the initial
main branch or automatic guarantees of the proposed source:

| Capability | Actual observed bound |
|---|---|
| R4 wide row construction | 147/147 explicitly mapped fixtures across 143/143 ordinary resource types with exact later PR49 candidate, 53 resource types observed at least once with a closed graph; Bundle, Binary and Parameters distinct bounded paths. Published 0.5.1/0.6.0 stable compatibility is **not** a 143-type claim. [Consolidated evidence](https://github.com/f-slg/fhirbuild/blob/5daf912fe55df48e7f20b7c8cda103540d83495c/CRAN-PREFLIGHT.md) |
| Multi-release structural development | 776/776 model-derived required-subset cases accepted and 776 unknown-field cases rejected, paired across DSTU2 1.0.2 (94), STU3 3.0.2 (117), R4 4.0.1 (146), R4B 4.3.0 (141), R5 5.0.0 (158), R6 6.0.0-snapshot1 (120). R6 is experimental. This is bounded structural shape coverage, not full resource constructors, terminology/profile validation or semantic conversion. [Integrated development CI 51995331443](https://github.com/f-slg/fhirbuild/actions/runs/51995331443) |
| R4/R5 semantic exact-wire subset | 38 reviewed synthetic semantic checks plus version-specific structural gates; precise wire and incompatible types refused in scope, not FHIRPath/invariant completeness or universal conversion. [Integrated development source](https://github.com/f-slg/fhirbuild/tree/d7e7ce6d6f1c0703cf76d9da3cd4d7457a5c4c07) |
| Historical source interoperability | Separate bounded DSTU1 Patient Profile inspection, one V3 ITI-44 synthetic patient-add adapter, and opaque CDA R2 source archive as DocumentReference/Binary, not semantic CDA translation; see [candidate documentation](https://github.com/f-slg/fhirbuild/tree/candidate/integrated-development-0.3-core-release-pin). |
| Native HL7 v2 ADT | Explicit v2.5.1 A01/A04 synthetic Patient/Encounter R4 adapter, with Windows/Linux R–Rust parity (100 messages, 75 accepted/25 refused), exact executable/source SHA and bounded pipes/time; no network or general hostile-process sandbox. [Exact Windows bridge CI 52002337836](https://github.com/f-slg/fhirbuild/actions/runs/52002337836). |
| Native HL7 v2 ORU | Separate experimental v2.5.1 ORU R01 lab subset, explicit final status, reviewed synthetic identifiers/units and precise decimal wire representation; 24 native negative cases and Windows/Linux R wrapper checks. [Exact ORU evidence](https://github.com/f-slg/fhirbuild/blob/experiment/native-oru-r4-lab-subset/docs/ORU-R4-LAB-SUBSET-EVIDENCE.md), [CI 52004236107](https://github.com/f-slg/fhirbuild/actions/runs/52004236107). Not general ORU, R5/R6 or clinical conversion. |

Native tools are optional separate trusted runners, not bundled executables;
the ordinary proposed R source package excludes the Rust lab. No compilation
or model fetch from package installation. Independently approve runner bytes
before use; hashes do not establish clinical authenticity or anonymity.

### Validator outcomes, not a certification badge

A separate [official offline R4 Validator 7.0.11 replay](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/OFFICIAL-VALIDATOR-R4-ALL-146.md)
of 146 selected concrete resource payloads produced 146 diagnostic results;
59 had zero fatal/error, 87 contained errors (including context-dependent
references, terminology, example URLs and extensions). HAPI accepted 145/146
in its distinct run, with the Parameters operation wrapper rejected at its
operation level. These are different validation contexts, not equivalent
or universal conformance. A separate [synthetic surveillance closed collection](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/OFFICIAL-VALIDATOR-SURVEILLANCE-GRAPH.md)
resolved all eight standalone unresolved-reference errors, with zero errors
and 12 retained warnings; missing code and dangling-reference controls failed.
No transaction executed. No clinical/terminology or government deployment
certification is claimed. Real data require governance, independent profile and
terminology checks, security review and receiving-system authorization.

Complementary components: [fhircore](https://github.com/f-slg/fhircore)
provides exact model metadata and identity contracts; [fhirstack](https://github.com/f-slg/fhirstack)
checks pinned integration; [fhircdm](https://github.com/f-slg/fhircdm)
is a separate experimental CDM-oriented package, with OMOP CDM 5.4 as its first bounded synthetic adapter (three tables on main), not part of the five-package
release freeze. This original package is MIT licensed; independent HL7 standards
and terminology rights apply. No official HL7/OHDSI affiliation or endorsement
is represented by the software, and FHIR name permission remains a prerequisite
for formal release.

## Scope and verification

- Current baseline: Patient, Observation, Encounter, Condition, Immunization,
  Specimen and DiagnosticReport, matching the pinned published API contract.
- Graph identity and simple literal relative references; no network access.
- Local files and collection/transaction JSON previews preserving original
  decimal representations when available.
- Unit tests cover mapping, cross-source duplication, missing targets, empty
  inputs, deterministic bundles, preservation of decimal scale, and overwrite
  protection. CI runs on Linux, Windows and macOS with R 4.1 coverage on Linux.
  The badge reflects CI status, not clinical certification.
- No claims of full R4 profile/terminology conformance or performance
  superiority. See the roadmap for independently validated milestones.

Run checks from a source checkout:

```r
install.packages(c("fhirviews", "testthat", "rcmdcheck"))
rcmdcheck::rcmdcheck(args = "--no-manual", error_on = "warning")
```

For usage questions or bugs, supply a minimal **synthetic** reproducer.
Never post health records, real patient identifiers, tokens or credentials.
HL7 FHIR is a standard of HL7 International; use of the name does not imply
official endorsement. MIT licensed.
