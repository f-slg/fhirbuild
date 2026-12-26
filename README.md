# fhirbuild

[![R-CMD-check](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/f-slg/fhirbuild/actions/workflows/R-CMD-check.yaml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE.md)

**Build linked HL7 FHIR R4 resources from explicit tabular mappings, verify
their graph, and produce reproducible local interchange artifacts.**

[Español](README.es.md) · [Roadmap](ROADMAP.md)

> Development baseline (0.1.0.9000). Not a clinical production system, a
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
