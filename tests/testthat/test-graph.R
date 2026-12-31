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
  expect_error(build_mapping("Bundle", c(id = "id")),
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

test_that("every supported type is a resource type", {
  types <- fhirbuild:::supported_types()
  expect_true(all(grepl("^[A-Z][A-Za-z]+$", types)))
  expect_false(anyDuplicated(types) > 0L)
})

test_that("contained resources are resolved inside their own resource", {
  skip_if_not("fhir_mapping_resources" %in% getNamespaceExports("fhirviews"),
              "this fhirviews does not build contained resources")
  medication <- function(link) build_graph(list(
    patients = patient_source(),
    requests = build_source(
      data.frame(id = "demo-m1", patient = "demo-p1", drug = "Demo"),
      build_mapping("MedicationRequest",
        fields = c(id = "id", "subject.reference" = "patient", "contained[0].code.text" = "drug"),
        constants = list(status = "active", intent = "order",
          "contained[0].resourceType" = "Medication", "contained[0].id" = "med",
          "medicationReference.reference" = link),
        references = c("subject.reference" = "Patient")))))
  refs <- build_manifest(medication("#med"))$references
  expect_setequal(refs$resolution, c("local", "contained"))
  expect_error(medication("#other"))
  # The graph check itself, without the one of fhirviews.
  loose <- list(list(resourceType = "Patient", id = "a", link = list(list(other = list(reference = "#x")))))
  expect_error(fhirbuild:::inspect_graph(loose, "allow_external"), class = "fhirbuild_reference_error")
})

test_that("educational URIs are retained without creating graph edges", {
  sheet <- "https://example.invalid/education"
  vaccinations <- build_source(
    data.frame(id = c("v1", "v2")),
    build_mapping("Immunization", fields = c(id = "id"),
      constants = list(status = "completed", "vaccineCode.text" = "Demo",
        "patient.reference" = "Patient/demo-p1", occurrenceDateTime = "2025-03-03",
        "education[0].reference" = sheet)))
  g <- build_graph(list(p = patient_source(), v = vaccinations))
  refs <- build_manifest(g)$references
  expect_identical(refs$source, c("Immunization/v1", "Immunization/v2"))
  expect_identical(refs$path, rep("patient.reference", 2L))
  expect_identical(refs$resolution, rep("local", 2L))
  json <- build_bundle_json(g, base_url = "https://example.invalid")
  bundle <- jsonlite::fromJSON(json, simplifyVector = FALSE)
  expect_identical(bundle$entry[[2L]]$resource$education[[1L]]$reference, sheet)
  expect_error(build_graph(list(v = vaccinations)), class = "fhirbuild_reference_error")
})

test_that("literature and expression URIs do not hide actual references", {
  skip_if_not("fhir_mapping_resources" %in% getNamespaceExports("fhirviews"),
              "this fhirviews does not build DetectedIssue and PlanDefinition")
  issue <- build_source(data.frame(id = "warning"), build_mapping("DetectedIssue",
    fields = c(id = "id"), constants = list(status = "final",
      reference = "https://example.invalid/literature",
      "patient.reference" = "Patient/demo-p1")))
  plan <- build_source(data.frame(id = "plan"), build_mapping("PlanDefinition",
    fields = c(id = "id"), constants = list(status = "active",
      "action[0].condition[0].kind" = "applicability",
      "action[0].condition[0].expression.language" = "text/fhirpath",
      "action[0].condition[0].expression.reference" = "https://example.invalid/expression")))
  g <- build_graph(list(issue = issue, plan = plan, p = patient_source()))
  expect_identical(build_manifest(g)$references$path, "patient.reference")
  expect_error(build_graph(list(issue = issue)), class = "fhirbuild_reference_error")
})

test_that("a contained resource may point back to its host", {
  skip_if_not("fhir_mapping_resources" %in% getNamespaceExports("fhirviews"),
              "this fhirviews does not build contained resources")
  source <- build_source(data.frame(id = c("p1", "p2")),
    build_mapping("Patient", fields = c(id = "id"), constants = list(
      "contained[0].resourceType" = "Provenance", "contained[0].id" = "pv",
      "contained[0].target[0].reference" = "#",
      "contained[0].recorded" = "2025-03-03T00:00:00Z",
      "contained[0].agent[0].who.display" = "Demo")))
  g <- build_graph(list(p = source))
  refs <- build_manifest(g)$references
  expect_identical(refs$source, c("Patient/p1", "Patient/p2"))
  expect_identical(refs$path, rep("contained[0].target[0].reference", 2L))
  expect_identical(refs$target, rep("#", 2L))
  expect_identical(refs$resolution, rep("container", 2L))
})

test_that("fragment resolution never borrows another host's contained id", {
  first <- list(resourceType = "Patient", id = "p1",
                contained = list(list(resourceType = "Organization", id = "org")),
                managingOrganization = list(reference = "#org"))
  second <- first
  second$id <- "p2"
  inspect <- fhirbuild:::inspect_graph
  refs <- inspect(list(first, second), "closed")$references
  expect_identical(refs$resolution, rep("contained", 2L))
  second$contained <- NULL
  expect_error(inspect(list(first, second), "allow_external"),
               class = "fhirbuild_reference_error")
  second$managingOrganization$reference <- "#"
  expect_error(inspect(list(second), "allow_external"),
               class = "fhirbuild_reference_error")
  first$contained[[2L]] <- list(resourceType = "Practitioner", id = "org")
  expect_error(inspect(list(first), "allow_external"), class = "fhirbuild_identity_error")
  first$contained[[2L]] <- NULL
  first$contained[[1L]]$contained <- list(list(resourceType = "Patient", id = "x"))
  expect_error(inspect(list(first), "closed"), class = "fhirbuild_reference_error")
})

test_that("external links and Bundle bases share HTTP authority checks", {
  g <- build_graph(list(p = patient_source()))
  inspect <- function(url) {
    resource <- list(resourceType = "Patient", id = "demo",
                     managingOrganization = list(reference = url))
    fhirbuild:::inspect_graph(list(resource), "allow_external")$references
  }
  for (bad in c("https:///base", "https://:443", "https://a.invalid:abc",
                "https://a.invalid:65536", "https://a.invalid:0",
                "https://a.invalid\\b", "https://test@a.invalid", "https://[::1",
                "https://[abc]", "https://[:::]", "https://.", "https://..")) {
    expect_error(build_bundle_json(g, base_url = bad), class = "fhirbuild_serialization_error")
    expect_error(inspect(paste0(bad, "/Organization/a")), class = "fhirbuild_reference_error")
  }
  root <- "https://[2001:db8::1]:8080/fhir"
  json <- build_bundle_json(g, "transaction", base_url = root)
  bundle <- jsonlite::fromJSON(json, simplifyVector = FALSE)
  expect_identical(bundle$entry[[1L]]$fullUrl, paste0(root, "/Patient/demo-p1"))
  expect_identical(inspect(paste0(root, "/Organization/a"))$resolution, "external")
})

test_that("explicit types match relative targets, children and their host", {
  inspect <- fhirbuild:::inspect_graph
  host <- list(resourceType = "Patient", id = "p",
    managingOrganization = list(reference = "#org", type = "Organization"),
    contained = list(
      list(resourceType = "Organization", id = "org"),
      list(resourceType = "Provenance", target = list(
        list(reference = "#", type = "Patient")))))
  observation <- list(resourceType = "Observation", id = "o",
    subject = list(reference = "Patient/p",
                   type = "https://hl7.org/fhir/StructureDefinition/Patient"))
  expect_identical(inspect(list(host, observation), "closed")$references$resolution,
                   c("contained", "container", "local"))
  observation$subject$type <- "https://hl7.org/fhir/StructureDefinition/Device"
  expect_error(inspect(list(host, observation), "allow_external"),
               class = "fhirbuild_reference_error")
  bad_host <- host
  bad_host$managingOrganization$type <- "Patient"
  expect_error(inspect(list(bad_host), "closed"), class = "fhirbuild_reference_error")
  host$contained[[2]]$target[[1]]$type <- "Device"
  expect_error(inspect(list(host), "closed"), class = "fhirbuild_reference_error")
})

test_that("Bundle identities survive URL dot-segment normalization", {
  root <- "https://example.invalid/fhir"
  g <- build_graph(list(p = patient_source("demo.1")))
  expect_match(build_bundle_json(g, base_url = root), "Patient/demo[.]1")
  for (path in c("/.", "/../base", "/%2E%2e/base")) {
    expect_error(build_bundle_json(g, base_url = paste0(root, path)),
                 class = "fhirbuild_serialization_error")
  }
  for (id in c(".", "..")) {
    graph <- build_graph(list(p = patient_source(id)))
    expect_error(build_bundle_json(graph, "transaction", base_url = root),
                 class = "fhirbuild_serialization_error")
  }
})

test_that("duplicate identities stay out of error messages", {
  error <- tryCatch(build_graph(list(a = patient_source(), b = patient_source())),
                    fhirbuild_identity_error = identity)
  expect_false(grepl("demo-p1", conditionMessage(error), fixed = TRUE))
  expect_identical(error$keys, "Patient/demo-p1")
})
