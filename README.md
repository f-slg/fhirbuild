# fhirbuild <img src="man/figures/logo.png" align="right" height="120" alt="fhirbuild hexagonal logo" />

[![R-CMD-check](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE.md)

**Build linked HL7® FHIR® R4 resources from explicit tabular mappings, verify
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

The supported types follow the installed version of `fhirviews`. With a
constructor that supports contained resources, `#id` resolves within a
single host and `#` points from a contained resource back to that host.
The manifest records these as `contained` and `container`, respectively.
The [R4 reference rules](https://hl7.org/fhir/R4/references.html)
distinguish those links from ordinary URIs. For example, the URL in
[`Immunization.education.reference`](https://hl7.org/fhir/R4/immunization-definitions.html#Immunization.education.reference)
stays in the Bundle and creates no graph edge. Identifier-only, URN and
versioned relative references remain outside this resolver.

For an explicitly reviewed offline transaction preview:

```r
build_bundle_json(graph, "transaction", base_url = "https://example.invalid/fhir")
```

For each non-empty Bundle, supply an explicit RESTful identity root; the
example uses a reserved non-resolving host. It produces unversioned fullUrls
so relative references resolve within the Bundle. The base is never contacted.
Use an HTTP(S) host without credentials, a query, a fragment or a history
segment. An explicit port must be between 1 and 65535.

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

### Recent reproducible QA — updated 2026-12-27 (UTC)

These milestones use isolated developer/QA branches, **not main or the proposed
0.2.0 frozen tarball**. Public workflows install pinned R sources in a
temporary library. R remains the user-facing language; compiled components are
optional internal implementation experiments.

| Experiment | Exact evidence, scope and limit |
|---|---|
| Phase 2 integrated R developer source | [7e722bcc](https://github.com/f-slg/fhirbuild/tree/7e722bccce608be7ac301051a728b58601576bc0), [CI 52022656023](https://github.com/f-slg/fhirbuild/actions/runs/52022656023), exact core 429a67d and views 8c5f480. Explicit provider pins, source/graph/terminology contracts, R4 source adapters and offline outcome reporting. Not a release. |
| Narrow HL7 v2.5.1 A01/I → R5 5.0.0 | [Developer API and fixture](https://github.com/f-slg/fhirbuild/blob/bbbfefebb8524e89b0b90cfec64387d22a60fac0/tests/testthat/test-hl7v2-r5-adt.R), [CI 52024789673](https://github.com/f-slg/fhirbuild/actions/runs/52024789673) 46 aggregate R assertions. Only synthetic inpatient admission Patient + Encounter with exact identity, version-specific repeating class CodeableConcept, source hash and closed collection. The independently replayed original wire (SHA256 `18b36c0307b1b23734a349b0a6d6b8620747c3da025311009e0478ef4af3ce9d`) was checked without reserialization by official Validator 7.0.11 against six exact cached packages [CI 52025221925](https://github.com/f-slg/fhircore/actions/runs/52025221925): zero errors/fatal, four retained warnings (synthetic identifier URI and narrative), one error in dangling-reference control. No general HL7 v2/R4→R5 or clinical conversion. |
| Internal Rust ER7 from R | [Portability evidence](https://github.com/f-slg/fhirbuild/blob/qa/internal-er7-rcall-portability/docs/QA-INTERNAL-ER7-PORTABILITY.md), [CI 52022267886](https://github.com/f-slg/fhirbuild/actions/runs/52022267886) exact `6ad78f0f4a567eb5414a3137b42e10ef03810fe2`: Linux R4.1.3 x86_64, Windows R4.6.2 UCRT GNU Rtools, macOS R4.6.2 ARM64, all 3 actual registered .Call paths passed. Each 20 ADT (15 accepted/5 refused), 3 ORU exact-wire positives, 10 malformed + 10 direct ABI refusals, stale/tampered-source controls and GC stress, equal portable digests. Temporary static Rust library; no external native executable in this test and **not installed** with fhirbuild. Earlier separate Linux [CI 52019488424](https://github.com/f-slg/fhirbuild/actions/runs/52019488424) internal/single/batch parity with 100 ADT and 7 ORU showed internal ADT 0.312 s vs single 1.178 s vs batch 0.305 s on one runner. These are bounded synthetic measurements, not global speed or a production SLA. |
| CDA R2 normative XSD prearchive | [QA wrapper report](https://github.com/f-slg/fhirbuild/blob/qa/cda-normative-schema-gate/docs/CDA-XSD-PREARCHIVE-GATE-QA.md), [CI 52024630846](https://github.com/f-slg/fhirbuild/actions/runs/52024630846) exact `bec604dbfe660faacd9c56b1bf76a76401e04da7`. Six exact local XSD hashes, two synthetic positive XML archived with original bytes retained; four schema-invalid and DTD/PI/caller-schema-location controls refused before archive, tampered XSD refused. Wrapper sourced only in isolated QA; the public installed archive API is unchanged. No template, signature, semantic or clinical transformation. |
| Published IPA Patient STU1 1.0.0 (R4) | [Published profile](https://hl7.org/fhir/uv/ipa/STU1/StructureDefinition-ipa-patient.html), [experiment report](https://github.com/f-slg/fhirbuild/blob/qa/official-ipa-profile-outcome/docs/QA-IPA-PROFILE-OUTCOME.md), [CI 52031133781](https://github.com/f-slg/fhirbuild/actions/runs/52031133781), exact `d858c08dd3facb08946afc0f395615a70816da0b`. Official Validator 7.0.11 loaded eight SHA-pinned packages, no egress or terminology server: base Patient missing identifier 0E/1W; IPA positive 0E/3W; IPA-declared Patient missing identifier 1E/2W. Installed `build_outcome_report()` preserved raw issues, exact input/outcome/profile configuration hashes and quarantined the negative case; stale/wrong evidence refused. API does not execute the validator or attest external provenance. IPA is the declared profile in the published Vulcan RWD Patient example, not a claim of complete IPA/Vulcan implementation. |

#### Explicitly opt-in R5 preview (development API only)

Use a fresh isolated R library; the exact candidate requires the pinned
upstream development sources, an independently obtained and extracted
official R5 model, and a locally built and explicitly approved native runner.
Do not substitute mutable branch tips or automatically fetch external models,
run arbitrary programs, or send source messages to a service.

```r
# Review sources and dependencies separately before staging these exact candidates.
remotes::install_github("f-slg/fhirviews",
    ref = "8c5f4805699398f66080965fe4de7cf87510d8de", upgrade = "never")
remotes::install_github("f-slg/fhircore",
    ref = "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607", upgrade = "never")
remotes::install_github("f-slg/fhirbuild",
    ref = "bbbfefebb8524e89b0b90cfec64387d22a60fac0", upgrade = "never")
library(fhirbuild)
m <- build_core_model("local/r5/package", "5.0.0",
    candidate_sha = "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607",
    expected_manifest =
      "sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1")
# Only after independently staging the reviewed runner and its SHA:
# result <- build_hl7v2_r5_adt(message, m, runner, approved_runner_sha256)
# result$bundle_json
# result$ledger
```

See the [R5 adapter notes](https://github.com/f-slg/fhirbuild/blob/experiment/native-adt-r5-admission/docs/EXPERIMENT-ADT-R5-ADMISSION.md)
for the fictional fixture, explicit exclusions and source ledger. Its own
`official_validator = "not_run"` status is intentional; the independent
exact-wire replay above is separate evidence. For the internal Rust QA see the
pinned CI build/lock steps: vetted crate sources are staged before locked
offline compilation; Linux no-egress was tested, Windows/macOS no OS-level
network isolation claimed. Shipping a native module requires a separate
[CRAN Rust packaging](https://cran.r-project.org/web/packages/using_rust.html)
rights/vendor/toolchain review and source tests. The proposed stable tarball
still contains no Rust lab. CDA and IPA reproduction steps live in their QA
reports and workflows; schema/IG/validator dependencies are pinned, staged
outside R package installation and not committed as copied external content.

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

HL7® and FHIR® are registered trademarks of Health Level Seven International. Their use does not constitute endorsement by HL7.
