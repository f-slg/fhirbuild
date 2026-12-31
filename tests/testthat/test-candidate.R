candidate_available <- function() {
  "fhir_mapping_resources" %in% getNamespaceExports("fhirviews")
}

test_that("legacy capability fallback is explicit and exclusions stay excluded", {
  capability <- build_capabilities()
  expect_false(anyDuplicated(capability$resource) > 0)
  expect_false(any(c("Bundle", "Parameters", "Binary") %in% capability$resource))
  for (type in c("Bundle", "Parameters", "Binary")) {
    expect_error(build_mapping(type, c(id = "id")),
                 class = "fhirbuild_mapping_error")
  }
  if (!any(c("fhir_mapping_resources", "fhir_mapa_recursos") %in%
           getNamespaceExports("fhirviews"))) {
    expect_setequal(capability$resource,
                    c("Patient", "Observation", "Encounter", "Condition",
                      "Immunization", "Specimen", "DiagnosticReport"))
    expect_true(all(capability$level == "legacy"))
    expect_error(build_mapping("MedicationRequest", c(id = "id")),
                 class = "fhirbuild_mapping_error")
    expect_error(build_fields("Patient"), class = "fhirbuild_capability_error")
  }
})

test_that("pinned candidate lane cannot silently fall back to CRAN", {
  if (!identical(Sys.getenv("FHIRBUILD_EXPECT_CANDIDATE"), "true")) {
    skip("Dedicated upstream candidate CI only")
  }
  expect_identical(Sys.getenv("FHIRBUILD_INSTALLED_CANDIDATE_SHA"),
                   Sys.getenv("FHIRBUILD_CANDIDATE_SHA"))
  expect_identical(as.character(utils::packageVersion("fhirviews")), "0.6.0.9000")
  capability <- build_capabilities()
  expect_equal(nrow(capability), 143L)
  expect_equal(sum(capability$level == "verified"), 19L)
  expect_equal(sum(capability$level == "general"), 124L)
  expect_true(candidate_available())
})

test_that("all reported resource types accept an id mapping declaration", {
  if (!candidate_available()) skip("Upstream resource report unavailable")
  capabilities <- build_capabilities()
  upstream <- getExportedValue("fhirviews", "fhir_mapping_resources")()
  expect_identical(capabilities$resource, upstream$resource)
  expect_identical(capabilities$level, upstream$level)
  # Structural mapping declaration is not proof that an id-only resource is valid.
  for (type in capabilities$resource) {
    expect_s3_class(build_mapping(type, c(id = "id")), "fhirbuild_mapping")
  }
})

candidate_patient <- function() {
  build_source(data.frame(id = "demo-p1"), build_mapping("Patient", c(id = "id")))
}

test_that("verified MedicationRequest and general Flag construct in one graph", {
  if (!candidate_available()) skip("Upstream candidate API unavailable")
  medication_map <- build_mapping("MedicationRequest",
    fields = c(id = "id", "subject.reference" = "subject",
               "medicationCodeableConcept.text" = "drug"),
    constants = list(status = "active", intent = "order"),
    references = c("subject.reference" = "Patient"))
  flag_map <- build_mapping("Flag",
    fields = c(id = "id", "subject.reference" = "subject",
               "code.text" = "flag", status = "state"),
    references = c("subject.reference" = "Patient"))
  med <- build_source(data.frame(id = "demo-r1", subject = "demo-p1", drug = "Synthetic medication"),
                      medication_map)
  flag <- build_source(data.frame(id = "demo-f1", subject = "demo-p1",
                       flag = "Synthetic flag", state = "active"), flag_map)
  graph <- build_graph(list(patient = candidate_patient(), medication = med, flag = flag))
  manifest <- build_manifest(graph)
  expect_identical(manifest$resources$key,
                   c("Patient/demo-p1", "MedicationRequest/demo-r1", "Flag/demo-f1"))
  expect_identical(manifest$resources$level, c("verified", "verified", "general"))
  expect_true(all(manifest$references$resolution == "local"))
  expect_true(all(manifest$references$resolved_key == "Patient/demo-p1"))
  expect_match(build_bundle_json(graph, base_url = "https://example.invalid/fhir"),
               '"resourceType":"Flag"')

  # The generalized constructor must reject a missing required medication field
  # and invalid Flag status, not merely emit syntactically valid JSON.
  invalid_med <- build_source(data.frame(id = "demo-bad-med", subject = "demo-p1"),
    build_mapping("MedicationRequest", c(id = "id", "subject.reference" = "subject"),
                  constants = list(status = "active", intent = "order"),
                  references = c("subject.reference" = "Patient")))
  expect_error(build_graph(list(patient = candidate_patient(), invalid = invalid_med)),
               class = "fhirviews_error_mapeo")
  invalid_flag <- build_source(data.frame(id = "demo-bad-flag", subject = "demo-p1",
                  flag = "Synthetic flag", state = "not-a-flag-status"), flag_map)
  expect_error(build_graph(list(patient = candidate_patient(), invalid = invalid_flag)),
               class = "fhirviews_error_mapeo")
  expect_error(build_mapping("MedicationRequest",
                  c(id = "id", "subject.reference" = "subject"),
                  references = c("subject.reference" = "Organization")),
               class = "fhirviews_error_mapeo")
  expect_true("status" %in% build_fields("Flag", required = TRUE)$field)
  expect_true("active" %in% build_codes("Flag", "status")$code)
  findings <- build_check(invalid_flag$data, flag_map)
  expect_true(nrow(findings) > 0L)
  expect_true(all(findings$row == 1))
})

test_that("contained references are scoped to their parent resource", {
  if (!candidate_available()) skip("Upstream contained mapping unavailable")
  mapping <- build_mapping("MedicationRequest", fields = c(
    id = "id", "subject.reference" = "patient",
    "contained[0].id" = "drug_id", "contained[0].code.text" = "drug",
    "medicationReference.reference" = "drug_ref"),
    constants = list(status = "active", intent = "order",
                     "contained[0].resourceType" = "Medication"),
    references = c("subject.reference" = "Patient"))
  # Identical contained ids in two different hosts must not collide.
  med <- build_source(data.frame(id = c("demo-r1", "demo-r2"),
       patient = "demo-p1", drug_id = "med1", drug = "Synthetic",
       drug_ref = "#med1"), mapping)
  graph <- build_graph(list(patient = candidate_patient(), medications = med))
  refs <- build_manifest(graph)$references
  expect_setequal(refs$resolved_key[refs$resolution == "contained"],
                  c("MedicationRequest/demo-r1#med1", "MedicationRequest/demo-r2#med1"))
  expect_match(build_bundle_json(graph, base_url = "https://example.invalid/fhir"),
               '"reference":"#med1"')
  bad <- build_source(data.frame(id = "demo-r3", patient = "demo-p1",
       drug_id = "med1", drug = "Synthetic", drug_ref = "#missing"), mapping)
  expect_error(build_graph(list(patient = candidate_patient(), medication = bad),
                           "allow_external"), class = "fhirviews_error_mapeo")
})

test_that("URI fields named reference are not literal graph references", {
  if (!candidate_available()) skip("General resource support unavailable")
  source <- build_source(data.frame(id = "demo-d1"), build_mapping(
    "DetectedIssue", fields = c(id = "id"), constants = list(status = "final",
    reference = "https://example.invalid/guidance")))
  graph <- build_graph(list(detected = source))
  expect_equal(nrow(build_manifest(graph)$references), 0L)
})
