# fhirbuild

**Explicit, offline FHIR resource construction and synthetic HL7 interoperability experiments in R.**

[Español](README.es.md) · [Integrated scope and evidence](docs/INTEGRATED-CANDIDATE.md) · [Security](SECURITY.md) · [Roadmap](ROADMAP.md)

**Unreleased development candidate 0.2.0.9000**, reviewed in [draft PR #2](https://github.com/f-slg/fhirbuild/pull/2). This repository is not a FHIR server, generic version converter, clinical validator, or government-ready deployment. Use only controlled synthetic data in the examples.

## What the package does

- Preserve the R4 table-to-resource API built on fhirviews; check logical identities, literal references, and local collection/transaction bundle previews without sending requests.
- Read exact version-specific local model metadata, and build narrowly supported synthetic structures with explicit field/type/cardinality/choice gates.
- Use the optional central fhircore candidate as the single shared base-element reader on the shared path. No duplicate FHIRPath evaluator or schema resolver there.
- Provide bounded, independent source experiments: native v2 ADT, one V3 patient-add interaction, opaque CDA R2 archival, and a DSTU1 legacy Profile inspector. Each declares unmapped semantics and fails closed outside its scope.

```mermaid
flowchart LR
  M[Exact local model files] --> C[fhircore: manifest, base elements and differences]
  C --> B[fhirbuild: explicit structural subset]
  T[Tabular synthetic source] --> V[fhirviews: R4 row engine]
  V --> G[fhirbuild: identity graph and bundle preview]
  H[HL7 v2 / V3 / CDA / DSTU1 synthetic source] --> A[Separate explicit adapters]
  A --> G
  G -. local offline result .-> E[fhiretl: bounded preview and checkpoint]
  E --> Q[fhirviews: SQL on FHIR analytics]
  S[fhirstack: exact integration gates] -. pins .-> C
  S -. pins .-> B
  S -. pins .-> V
  S -. pins .-> E
```

The adapters do not imply one universal resource pipeline or common semantic mapping. For example, the CDA archive preserves the original bytes; the V3 adapter does not assign a logical Patient id or merge a registry record. The shared core compares structures, not clinical equivalence.

## Exact scope and status

| Release | Official base metadata | Explicit, tested structural subset |
|---|---|---|
| DSTU1 0.0.82 | Separate legacy observed index | Patient primitive payload inspection using actual historical Profile, not a modern constructor |
| DSTU2 1.0.2 | 94 concrete types | Patient, Observation (restricted fields) |
| STU3 3.0.2 | 117 | Patient, Observation (restricted fields) |
| R4 4.0.1 | 146, including 143 row and 3 special payloads | Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport |
| R4B 4.3.0 | 141 | Patient, Observation (restricted fields) |
| R5 5.0.0 | 158 | Patient, Observation, Encounter, Immunization, Organization, DiagnosticReport |
| R6 6.0.0-snapshot1 | 120 | Experimental Patient/Observation subset; **ballot snapshot, not stable** |

**776 concrete resource-version pairs are base-model introspection evidence, not 776 complete constructors.** R4 mapping discovery with exact fhirviews PR49 exposes 143 row types (19 upstream verified, 124 general); published 0.5.1 is the seven-type fallback. Bundle, Binary and Parameters are special containers/payloads, not ordinary table-row types. The release-specific structural experiments used 20 positive synthetic resource-version cases; DSTU1 inspection is separate.

| Source protocol | Supported experiment | Explicitly not supported |
|---|---|---|
| HL7 v2.5.1 ER7 | Synthetic ADT A01 inpatient, A04 outpatient; R4 Patient + Encounter collection | ORU, other events/versions, ACK/live transports, arbitrary clinical mapping |
| HL7 V3 NE2008 / IHE ITI-44 | One synthetic PRPA_IN201301UV02 Add to R4 Patient fields | Other interaction versions, PIX matching/merge, SOAP, registry updates |
| CDA R2 | Synthetic opaque archive into R4 DocumentReference + Binary | Semantic CDA/C-CDA → Composition, signature validation or transfer |
| DSTU1 0.0.82 | Pinned historical Patient Profile primitive inspection | Full legacy construction, modern id assumptions, semantic migration |

## Install deliberately in an isolated development R library

These are exact experimental source pins, not CRAN releases. Review dependencies and use a fresh library. The API never fetches models, installs companions, runs cargo automatically, or submits FHIR transactions.

```r
install.packages(c("remotes", "digest", "jsonlite", "xml2"))
remotes::install_github("f-slg/fhirviews",
  ref = "672ada20e29a878cd34ea05a5efcc4d6674c1f09", upgrade = "never")
remotes::install_github("f-slg/fhircore",
  ref = "05c2a73b8d82678a2fbaabf9ca66baee63d4e351", upgrade = "never")
remotes::install_github("f-slg/fhirbuild",
  ref = "aaf806d2fed32e33661aeb9c75aa7b5ccb1df7a3", upgrade = "never")
library(fhirbuild)
```

The exact tested fhirbuild code is aaf806d2; current branch documentation may advance independently. The existing table mapping API also works against the published fhirviews 0.5.1 fallback. Optional fhircore is used only when requesting shared model functionality; it must be installed from the exact candidate source. Runtime candidate SHA is explicit installation attestation; where RemoteSha is present it is checked. For a source install without recorded commit SHA verify the checkout before installation. An installed version/metadata match does not establish cryptographic binary integrity.

## Examples

All examples are original synthetic fixtures or deliberately require local official model files; do not use real patient data.

### 1. R4 table-to-resource graph

```r
tab <- data.frame(id = c("DEMO-P1", "DEMO-P2"),
                  gender = c("unknown", "female"))
mapping <- build_mapping("Patient", fields = c(id = "id", gender = "gender"))
graph <- build_graph(list(patients = build_source(tab, mapping)))
build_manifest(graph)
build_bundle_json(graph, type = "collection",
                  base_url = "https://example.invalid/fhir")
```

The serializing graph preserves original resource representations. Literal references and identity duplicates are checked locally, not remotely resolved. Transaction previews are not submissions.

### 2. Exact local R4/R5 model and structural assembly

Supply exact original official local tarballs from the HL7 package registry (4.0.1 and 5.0.0); the SHA-256 locks are listed in [versioned construction](docs/VERSIONED-CONSTRUCTION.md). The shared path requires the already extracted flat package directory containing package.json and base StructureDefinition JSON files as documented in [core adapter](docs/CORE-MODEL-ADAPTER.md). No model is downloaded at runtime.

```r
# Local exact official archive; verifies its full SHA before extracting known files.
p <- build_versioned("Patient",
  list(id = "DEMO-P", active = TRUE, birthDate = "2000-02-29"),
  version = "4.0.1",
  model_archive = "local/hl7.fhir.r4.core-4.0.1.tgz")

schema <- build_model_schema("4.0.1",
  "local/hl7.fhir.r4.core-4.0.1.tgz")
build_schema_fields(schema, "Observation")

# Shared candidate path; local extracted official model, independently checked.
pin <- "05c2a73b8d82678a2fbaabf9ca66baee63d4e351"
m4 <- build_core_model("local/r4/package", "4.0.1", candidate_sha = pin)
m5 <- build_core_model("local/r5/package", "5.0.0", candidate_sha = pin)
build_core_catalog(m4)
build_core_elements(m5, "Observation")
fhircore::core_model_diff(m4$handle, m5$handle, "Observation")$counts

synthetic <- list(resourceType = "Observation", id = "DEMO-O",
  status = "final", code = list(text = "Synthetic observation"),
  component = list(list(code = list(text = "Synthetic component"),
                        valueInteger = 7L)))
result <- build_structural(m4, synthetic)
result$resource
result$diagnostics  # unexamined FHIRPath, terminology and profiles are explicit

# Unknown fields are rejected, even when strict = FALSE (no partial output).
bad <- synthetic
bad$unknownElement <- "not emitted"
build_structural(m4, bad, strict = FALSE)$accepted
```

Exact model release controls available paths, required nested fields, cardinality, primitive and choice types. Only the documented shape subset is admitted; no general datatype inference. R4/R5 have different Encounter.class shapes and Observation.value[x] alternatives. Legacy shapes have narrower gates, not R4 mappings relabelled.

### 3. Native synthetic HL7 v2.5.1 ADT

Build the trusted CLI locally in a verified checkout of the exact tested commit. The tokenizer uses bounded parsing; the CLI uses locked SHA-256 dependencies. The R package does not bundle the executable or invoke cargo automatically.

```sh
git clone https://github.com/f-slg/fhirbuild.git
cd fhirbuild
git checkout --detach aaf806d2fed32e33661aeb9c75aa7b5ccb1df7a3
cargo build --locked --release --manifest-path rust/er7/Cargo.toml --bin fhirbuild-er7
```

```r
runner <- "rust/er7/target/release/fhirbuild-er7"
# This observes the local digest. In a governed deployment, compare against
# an independently approved digest before using it; prototype pin is optional.
runner_hash <- digest::digest(runner, algo = "sha256", file = TRUE)
adt <- paste0(paste(c(
  "MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^A01^ADT_A01|DEMO-MSG|T|2.5.1",
  "EVN|A01|20261226",
  "PID|1||DEMO-P^^^DEMO^MR||DemoFamily^DemoGiven||20000229|F",
  paste0("PV1|", paste(c("1", "I", rep("", 16), "DEMO-V^^^DEMO^VN"),
                      collapse = "|"))
), collapse = "\r"), "\r")
adt_out <- build_hl7v2(adt, runner, target = "4.0.1",
                        runner_sha256 = runner_hash)
adt_out$bundle
adt_out$input_sha256
```

Unix shell is required by the hardened wrapper. It uses an executable size cap/private copy, optional exact runner SHA, bounded input, timeout and shell output-file limit, exact input SHA, literal JSON parsing, and separate canonical ER7 source field/graph checks. This is **not** a general hostile-process sandbox or a portable Windows/macOS native binding. No actual patient data, ORU conversion or live transport.

### 4. Restricted synthetic V3 ITI-44 Add

The following fixture was authored for this repository's strict local synthetic grammar, not copied from a normative example. It deliberately uses demo identifiers and fixed test metadata.

```r
v3 <- paste0(
  '<?xml version="1.0" encoding="UTF-8"?>',
  '<PRPA_IN201301UV02 xmlns="urn:hl7-org:v3" ITSVersion="XML_1.0">',
  '<id root="2.999.4" extension="DEMO-MSG-01"/>',
  '<creationTime value="20200101000000+0000"/>',
  '<interactionId root="2.16.840.1.113883.1.6" extension="PRPA_IN201301UV02"/>',
  '<processingCode code="T"/><processingModeCode code="T"/><acceptAckCode code="AL"/>',
  '<receiver typeCode="RCV"><device classCode="DEV" determinerCode="INSTANCE"><id root="2.999.2"/></device></receiver>',
  '<sender typeCode="SND"><device classCode="DEV" determinerCode="INSTANCE"><id root="2.999.3"/></device></sender>',
  '<controlActProcess classCode="CACT" moodCode="EVN">',
  '<code code="PRPA_TE201301UV02" codeSystem="2.16.840.1.113883.1.18"/>',
  '<subject typeCode="SUBJ" contextConductionInd="false">',
  '<registrationEvent classCode="REG" moodCode="EVN"><id nullFlavor="NA"/><statusCode code="active"/>',
  '<subject1 typeCode="SBJ"><patient classCode="PAT">',
  '<id root="2.999.1" extension="DEMO-PAT-01"/><statusCode code="active"/>',
  '<patientPerson classCode="PSN" determinerCode="INSTANCE">',
  '<name><family>DemoFamilyA</family><given>DemoGivenA</given></name>',
  '<administrativeGenderCode code="F" codeSystem="2.16.840.1.113883.5.1"/>',
  '<birthTime value="20000229"/></patientPerson>',
  '<providerOrganization classCode="ORG" determinerCode="INSTANCE">',
  '<id root="2.999.1"/><name>Demo Organization</name><telecom value="tel:+1-202-555-0100"/>',
  '</providerOrganization></patient></subject1>',
  '<custodian typeCode="CST"><assignedEntity classCode="ASSIGNED"><id root="2.999.1"/>',
  '<assignedOrganization classCode="ORG" determinerCode="INSTANCE"><name>Demo Organization</name></assignedOrganization>',
  '</assignedEntity></custodian></registrationEvent></subject></controlActProcess></PRPA_IN201301UV02>'
)
v3_out <- build_v3_patient_add(charToRaw(v3))
v3_out$resource
v3_out$ledger
```

No FHIR logical id is derived from the business identifier, no patient matching, registry action or SOAP. Opaque XML source and SHA are retained for the synthetic fixture.

### 5. CDA R2 opaque archive, not translation

```r
cda <- charToRaw(paste0(
  '<?xml version="1.0" encoding="UTF-8"?>',
  '<ClinicalDocument xmlns="urn:hl7-org:v3">',
  '<typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>',
  '<id root="2.25.0" extension="DEMO-DOC1"/>',
  '<code code="DEMO"/><title>DEMO synthetic archive</title>',
  '<effectiveTime value="20261226"/><confidentialityCode code="N"/>',
  '<recordTarget/><author/><custodian/>',
  '<component><structuredBody/></component></ClinicalDocument>'
))
archive <- build_cda_archive(cda)
archive$source_sha256
archive$bundle
archive$signature
```

The local XML grammar is not a full CDA schema. Binary preserves the exact input bytes, DocumentReference points to it, and the ledger notes unconverted semantics. DTD/entity declarations, XInclude and non-XML-declaration processing instructions fail closed. Original signature markings are not verified or transferred.

### 6. Historical DSTU1 original Profile inspection

Obtain the exact archived official [Patient Profile](https://hl7.org/fhir/DSTU1/patient.profile.json) independently. The package checks the original observed SHA-256; it does not ship or reconstruct that schema.

```r
original_profile <- readBin("local/patient.profile.json", "raw", n = 4194305L)
historical <- charToRaw(
  '{"resourceType":"Patient","birthDate":"2000-02-29","deceasedBoolean":false,"active":true}'
)
inspect_dstu1_patient(historical, original_profile, synthetic_id = "DEMO-P")
```

DSTU1 uses a historical Profile rather than StructureDefinition. Its birthDate is dateTime, gender is CodeableConcept, and body id is not a field in this Profile. The tiny inspector only checks supported primitive fields; the DEMO id is an external fixture label, not inserted into the wire object.

## Reliability, loss and security boundaries

- Unknown fields, prohibited/unsupported complex shapes and mismatched versions or package hashes fail closed. The structural non-strict path returns a rejection ledger **without a partial resource**.
- An explicit opaque-preservation/loss ledger is not semantic equivalence. Unexamined FHIRPath invariants, profiles, terminology and reference resolution are marked as such.
- XML adapters are offline and bounded, reject DTD/XXE declarations, XInclude and non-declaration PIs, use NONET without entity expansion, and never copy legal attestations onto new documents. These are synthetic security regression gates, not a formal parser security audit.
- R/native process, byte, field and bounded structure limits are not a security sandbox or clinical authorization. Hashes identify exact bytes, not anonymity or authenticity.
- No patient data, credentials, licensed model artifacts or clinical samples are committed. Test data is synthetic; exact official model artifacts are supplied locally or fetched by CI setup only, never by package APIs.
- Independent clinical/profile/terminology validation, source semantic maps, production transport/identity governance, privacy assessment, operational acceptance and reproducible dependency evidence remain distinct gates.

## Integrated verification

[Exact integrated CI run 51978471315](https://github.com/f-slg/fhirbuild/actions/runs/51978471315) passed two Linux R release lanes: published fhirviews 0.5.1 + R4, and exact PR49 candidate + R5. Both used exact core 05c2a73, locked Rust and actual R4/R5/DSTU1 sources. **8,451 installed assertion executions across overlapping suites**, not distinct tests (4,090 + 4,361). Both R CMD checks: 0 errors, 0 warnings, 0 notes. Stable lane intentional skips: five candidate-only checks plus additional-release suite; PR49 lane: additional-release suite only. Earlier separate six-release tests remain separate evidence.

See [source SHA manifest](docs/FEATURE-SOURCES.tsv), [integrated evidence](docs/INTEGRATED-CANDIDATE.md), [schema coverage](docs/MODEL-SCHEMA-COVERAGE.md), [multi-release scope](docs/MULTIRELEASE-STRUCTURE-COVERAGE.md), [native benchmark evidence](docs/ADT-BENCHMARK-EVIDENCE.md), and source adapter documentation. Synthetic throughput is not a production SLA.

## Ecosystem and attribution

Complementary components: [fhircore](https://github.com/f-slg/fhircore), [fhirviews](https://github.com/f-slg/fhirviews), [fhiretl](https://github.com/f-slg/fhiretl), [fhirstack](https://github.com/f-slg/fhirstack). FHIR and HL7 standards are maintained by HL7 International; no official endorsement or clinical certification is implied. This project's original code is MIT licensed. Official model edition, licenses and terminology use restrictions must be respected independently; no licensed schema redistribution is included.

Author: Ronald Fabricio Salas Guerrero · [ORCID](https://orcid.org/0000-0001-5077-1522)

## Resumen en español

fhirbuild construye vistas preliminares FHIR R4 a partir de datos tabulares y permite ensayar de forma explícita subconjuntos sintéticos de modelos FHIR seleccionados. La introspección de 776 pares recurso-versión **no equivale** a 776 constructores ni a validación clínica. Los adaptadores v2 ADT, V3 ITI-44, CDA y DSTU1 tienen contratos separados y rechazan datos no admitidos. R6 sigue siendo una versión experimental. La PR #2 integra las pruebas previas sin publicar ni fusionar ninguna versión. Los ejemplos completos anteriores son locales y sintéticos.

## Consolidated R4 operation/graph release-preflight candidate

This separate proposed 0.2.0 source includes the exact tested history-reference graph change, standalone Parameters operation constructor and released-interface core adapter. Availability matters: **all 143 FHIR R4 row constructors require exact fhirviews PR49 candidate** (not the published 0.5.1 baseline). The released baseline remains bounded by its actual `build_capabilities()` output. Do not interpret 143 resource names as all possible element combinations, validated profiles, production compatibility, or published availability.

Historical relative targets such as `Type/id/_history/version` are verified at the actual R4 Reference field of the actual host/contained resource via the engine's StructureDefinition-derived field help. They resolve locally only with the exact explicit meta.versionId and retain the full versioned key in the ledger (`history_local`). Otherwise the explicit `allow_external` policy records `history_missing`; default closed fails. Unknown paths, unsupported forms and missing local fragments still reject. Never infer historical equality from bare logical identity.

For a separately installed proposed **fhircore 0.1.0** release-interface source, use `build_core_model(directory, "4.0.1", candidate_sha = NULL, expected_manifest = configured_pin)`. The provider version, API contract, observed official model manifest and actual local bytes are checked. The optional external pin must agree. Explicit development candidate SHA remains an opt-in separate path. Core first must actually be published and vetted before claiming CRAN availability.

Once `model` is a verified local R4 model handle, a standalone operation payload can be assembled without flattening or persistent resource identity:

```r
params <- fhirbuild::build_parameters(model, list(
  list(name = "demo", valueString = "Synthetic example"),
  list(name = "count", valueInteger = 2L),
  list(name = "parts", part = list(list(name = "active", valueBoolean = TRUE)))
))
params$json
params$diagnostics
```

The Parameters API only supports 7 explicit primitive choices, at most one nested part level, and the existing separately checked synthetic embedded-resource subset. It enforces name, exactly one payload and bounded count/bytes; it does not implement OperationDefinition-specific inputs, profile validation, terminology, clinical verification, reference resolution, server execution or persistence. Binary opaque CDA archive and collection/transaction preview Bundle remain separate APIs. Source: [HL7 R4 Parameters](https://hl7.org/fhir/R4/parameters-definitions.html).

Independent feature evidence before consolidation: history [147/147 full mapped fixtures and 143/143 row types, with 53 types observed closed](https://github.com/f-slg/fhirbuild/actions/runs/51986269889); Parameters [23 assertions against actual R4 model](https://github.com/f-slg/fhirbuild/actions/runs/51986798215); released-interface [source-pair preflight and 21 adapter assertions](https://github.com/f-slg/fhirbuild/actions/runs/51987272270). These are distinct from clinical validation and past 776 model-inventory/structural coverage metadata. See CRAN-PREFLIGHT.md for release gates. No main merge, CRAN submission or release.
