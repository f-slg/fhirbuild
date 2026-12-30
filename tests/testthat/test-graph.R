patient_source <- function(ids = "demo-p1") {
  build_source(data.frame(person_id = ids),
               build_mapping("Patient", c(id = "person_id")))
}

observation_source <- function(ids = "demo-o1", patients = "demo-p1",
                               amount = "72.00") {
  build_source(data.frame(record_id = ids, patient_id = patients, amount = amount),
               build_mapping("Observation",
                 fields = c(id = "record_id",
                   "subject.reference" = "patient_id",
                   "valueQuantity.value" = "amount"),
                 constants = list(status = "final",
                   "code.coding[0].system" = "http://loinc.org",
                   "code.coding[0].code" = "29463-7",
                   "valueQuantity.unit" = "kg"),
                 references = c("subject.reference" = "Patient")))
}

test_that("construction preserves identities, reference resolution and decimal scale", {
  graph <- build_graph(list(patients = patient_source(),
                            observations = observation_source()))
  m <- build_manifest(graph)
  expect_identical(m$resources$key, c("Patient/demo-p1", "Observation/demo-o1"))
  expect_identical(m$resources$source, c("patients", "observations"))
  expect_identical(m$references$source, "Observation/demo-o1")
  expect_identical(m$references$target, "Patient/demo-p1")
  expect_identical(m$references$resolution, "local")
  expect_s3_class(build_resources(graph), "fhir_recursos")
  expect_match(build_bundle_json(graph, base_url = "https://example.invalid/fhir"), '"value":72[.]00')
  transaction <- build_bundle_json(graph, "transaction",
                                   base_url = "https://example.invalid/fhir")
  expect_match(transaction, '"value":72[.]00')
  object <- jsonlite::fromJSON(transaction, simplifyVector = FALSE)
  expect_identical(object$type, "transaction")
  expect_identical(object$entry[[1]]$request$url, "Patient/demo-p1")
  expect_identical(object$entry[[1]]$fullUrl,
                   "https://example.invalid/fhir/Patient/demo-p1")
  expect_identical(object$entry[[2]]$fullUrl,
                   "https://example.invalid/fhir/Observation/demo-o1")
  expect_error(build_bundle_json(graph), class = "fhirbuild_serialization_error")
  expect_error(build_bundle_json(graph, base_url = "https://example.invalid/fhir?token=bad"),
               class = "fhirbuild_serialization_error")
  expect_identical(object$entry[[2]]$request$method, "PUT")
  expect_identical(object$entry[[2]]$resource$subject$reference, "Patient/demo-p1")
  expect_identical(transaction, build_bundle_json(graph, "transaction",
                    base_url = "https://example.invalid/fhir/"))
})

test_that("mapping and source errors are rejected", {
  expect_error(build_mapping("MedicationRequest", c(id = "id")),
               class = "fhirbuild_mapping_error")
  expect_error(build_mapping("Patient", c(id = "pid", id = "other")),
               class = "fhirbuild_mapping_error")
  expect_error(build_source(data.frame(wrong = "x"),
                            build_mapping("Patient", c(id = "pid"))),
               class = "fhirbuild_source_error")
  expect_error(build_graph(list(patient_source())), class = "fhirbuild_source_error")
})

test_that("duplicate ids across tables and unresolved references fail closed", {
  expect_error(build_graph(list(first = patient_source(), second = patient_source())),
               class = "fhirbuild_identity_error")
  expect_error(build_graph(list(observations = observation_source())),
               class = "fhirbuild_reference_error")
  graph <- build_graph(list(observations = observation_source()), "allow_external")
  expect_identical(build_manifest(graph)$references$resolution, "missing")
  graph <- build_graph(list(observations = observation_source(),
                            patients = patient_source()))
  expect_identical(build_manifest(graph)$references$resolution, "local")
})

test_that("empty inputs are safe and transaction previews require a resource", {
  graph <- build_graph(list())
  expect_equal(nrow(build_manifest(graph)$resources), 0L)
  expect_identical(build_bundle_json(graph),
                   '{"resourceType":"Bundle","type":"collection"}')
  expect_error(build_bundle_json(graph, "transaction"),
               class = "fhirbuild_graph_error")
})

test_that("writers preserve decimals and refuse unapproved replacement", {
  graph <- build_graph(list(patients = patient_source(),
                            observations = observation_source()))
  file <- tempfile(fileext = ".ndjson")
  on.exit(unlink(file))
  expect_identical(build_write(graph, file), file)
  original <- readLines(file)
  expect_length(original, 2L)
  expect_match(original[[2]], '"value":72[.]00')
  expect_error(build_write(graph, file), class = "fhirbuild_serialization_error")
  expect_identical(readLines(file), original)
  build_write(graph, file, format = "collection", overwrite = TRUE,
              base_url = "https://example.invalid/fhir")
  expect_identical(jsonlite::fromJSON(file)$type, "collection")
})

test_that("the types come from fhirviews when it lists them", {
  expect_true(all(c("Patient", "Observation") %in% fhirbuild:::supported_types()))
  expect_error(build_mapping("Nada", c(id = "id")), class = "fhirbuild_mapping_error")
  expect_error(build_mapping(NA_character_, c(id = "id")), class = "fhirbuild_mapping_error")
})
