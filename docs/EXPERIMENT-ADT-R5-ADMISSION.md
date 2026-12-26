# Experimental synthetic A01 admission → R5 collection preview
Based on exact phase2 fhirbuild 7e722bccce608be7ac301051a728b58601576bc0 (latest tested core429a candidate gate; earlier provider pins preserved). This is a separate developer experiment, no release or CRAN, no mandatory native dependency. API uses the existing validated R4 synthetic ER7 adapter with explicit approved runner SHA and the exact local R5 model 5.0.0 via shared core. No new internal Rust QA bridge or general version conversion. Only A01/I synthetic inpatient admission with in-progress/IMP preserved; A04/planned R4 teaching convention and other events/versions refused. The [R5 Encounter definition](https://hl7.org/fhir/R5/encounter-definitions.html) specifies class as repeating CodeableConcept and required status. Model exact class min/max/type, status and subject checked before runner; R4 class single Coding becomes one R5 CodeableConcept with one preserved Coding. The original synthetic Patient subset and local Encounter identity, subject, fullUrls and permitted explicit status remain unchanged. Per-resource exact R5 structural subset and explicit closed two-resource target graph are checked, but not generic Bundle/profile/FHIRPath/terminology validation. The [HL7 v2-to-FHIR guide](https://build.fhir.org/ig/HL7/v2-to-fhir/index.html) is a separate R4-based mapping project; this collection preview does not implement its full message Bundle, MessageHeader, Provenance, mappings or clinical semantics.

```r
# Independent official extracted R5 package and reviewed local native runner.
m <- build_core_model("local/r5/package","5.0.0",
  candidate_sha="429a67d2ad7d8d9bf42ba85bcd0937fdb763a607",
  expected_manifest="sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1")
# See original synthetic A01 fixture in tests/testthat/test-hl7v2-r5-adt.R.
# result <- build_hl7v2_r5_adt(message, m, runner, approved_runner_sha256)
# result$bundle_json
# result$ledger
```

Original bytes retained only in caller memory, explicit original input, intermediate R4 wire and target R5 Bundle SHA-256, model/definition/datatype provenance and omission ledger returned. No actual clinical data, terminology inference, diagnosis, live transaction, remote model fetch or profile validation. Independent official R5 Validator 7.0.11 evidence must be separately obtained using exact model dependency lock and controls; runtime API explicitly labels official_validator not_run. QA stages permitted exact locked dependencies/model archive before offline runner build and actual R tests. Only original synthetic fixture target bytes printed for independent validator replay; no clinical records or clinical certification.
