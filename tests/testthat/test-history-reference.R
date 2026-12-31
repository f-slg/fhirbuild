test_that("version-specific history references require exact path and version identity", {
  skip_if_not("fhir_mapping_fields" %in% getNamespaceExports("fhirviews"))
  skip_if_not("Provenance" %in% build_capabilities()$resource)
  mk <- function(version = NULL, history = "ServiceRequest/demo-s/_history/1") {
    p <- list(resourceType="Patient",id="demo-p")
    req <- list(resourceType="ServiceRequest",id="demo-s",status="active",intent="order",
                subject=list(reference="Patient/demo-p"))
    if (!is.null(version)) req$meta <- list(versionId=version)
    req$contained <- list(list(resourceType="Provenance",id="demo-proof",
        target=list(list(reference=history)),recorded="2026-01-01T00:00:00Z",
        agent=list(list(who=list(display="Synthetic agent")))))
    list(p,req)
  }
  # Exact underlying graph audit function for malformed/unknown paths that
  # should not pass public mapping. No inferred resource/version identity.
  scan <- function(x, policy="closed") fhirbuild:::inspect_graph(x,policy)$references
  expect_error(scan(mk()),class="fhirbuild_reference_error")
  m <- scan(mk(),"allow_external")
  expect_identical(m$resolution[m$path=="contained[0].target[0].reference"],"history_missing")
  expect_true(is.na(m$resolved_key[m$resolution=="history_missing"]))
  m <- scan(mk("1"))
  expect_identical(m$resolution[m$path=="contained[0].target[0].reference"],"history_local")
  expect_identical(m$resolved_key[m$resolution=="history_local"],"ServiceRequest/demo-s/_history/1")
  expect_error(scan(mk("2")),class="fhirbuild_reference_error")
  expect_error(scan(mk(history="UnknownResource/demo-s/_history/1"),"allow_external"),
               class="fhirbuild_reference_error")
  expect_error(scan(mk(history="ServiceRequest/demo-s/_history/a/b"),"allow_external"),
               class="fhirbuild_reference_error")
  wrong_path <- mk("1")
  wrong_path[[2]]$contained[[1]]$invalid <- wrong_path[[2]]$contained[[1]]$target
  wrong_path[[2]]$contained[[1]]$target <- NULL
  expect_error(scan(wrong_path,"allow_external"),class="fhirbuild_reference_error")
  wrong_type <- mk("1")
  wrong_type[[2]]$contained[[1]]$resourceType <- "Patient"
  expect_error(scan(wrong_type,"allow_external"),class="fhirbuild_reference_error")
  wrong_target <- mk("1")
  wrong_target[[2]]$subject$reference <- "ServiceRequest/demo-s/_history/1"
  expect_error(scan(wrong_target,"allow_external"),class="fhirbuild_reference_error")
  plain <- scan(mk(history="ServiceRequest/demo-s"))
  expect_true(all(plain$resolution=="local"))
  external <- scan(mk(history="https://example.invalid/fhir/ServiceRequest/demo-s/_history/1"),"allow_external")
  expect_true("external" %in% external$resolution)
  contained <- mk()
  contained[[2]]$contained[[1]]$target[[1]]$reference <- "#"
  expect_true("container" %in% scan(contained)$resolution)
  expect_error(scan(c(mk("1"),list(mk("2")[[2]]))),class="fhirbuild_identity_error")
})

test_that("public mapping preserves history reference source lexeme without resolving logical id", {
  skip_if_not("fhir_mapping_fields" %in% getNamespaceExports("fhirviews"))
  skip_if_not("Provenance" %in% build_capabilities()$resource)
  p <- build_source(data.frame(id="demo-p"),build_mapping("Patient",c(id="id")))
  mk <- function(type,version=NULL) {
    constants <- list(status="active",intent="order",
      "contained[0].resourceType"="Provenance","contained[0].id"="demo-proof",
      "contained[0].target[0].reference"="ServiceRequest/demo-s/_history/1",
      "contained[0].recorded"="2026-01-01T00:00:00Z",
      "contained[0].agent[0].who.display"="Synthetic agent",
      "relevantHistory[0].reference"="#demo-proof")
    if (type=="ServiceRequest") constants[["subject.reference"]] <- "Patient/demo-p"
    else constants$status <- "requested"
    if (!is.null(version)) constants[["meta.versionId"]] <- version
    build_source(data.frame(id=if(type=="Task")"demo-t" else "demo-s"),
      build_mapping(type,c(id="id"),constants=constants))
  }
  req <- mk("ServiceRequest")
  task <- mk("Task")
  expect_error(build_graph(list(patient=p,request=req,task=task)),class="fhirbuild_reference_error")
  g <- build_graph(list(patient=p,request=req,task=task),"allow_external")
  r <- build_manifest(g)$references
  expect_equal(sum(r$resolution=="history_missing"),2)
  expect_match(build_bundle_json(g,base_url="https://example.invalid/fhir"),
               '"reference":"ServiceRequest/demo-s/_history/1"',fixed=TRUE)
  g2 <- build_graph(list(patient=p,request=mk("ServiceRequest","1"),task=task))
  expect_equal(sum(build_manifest(g2)$references$resolution=="history_local"),2)
})

test_that("versioned references keep the type check and safe Bundle identities", {
  skip_if_not("fhir_mapping_fields" %in% getNamespaceExports("fhirviews"))
  encounter <- function(...) build_source(data.frame(id = "demo-e1"),
    build_mapping("Encounter", c(id = "id"), constants = list(
      status = "planned", class.code = "AMB",
      class.system = "http://terminology.hl7.org/CodeSystem/v3-ActCode", ...)))
  graph <- build_graph(list(e = encounter(
    subject.reference = "Patient/demo-p1/_history/..")), "allow_external")
  expect_identical(build_manifest(graph)$references$resolution, "history_missing")
  expect_error(build_bundle_json(graph, base_url = "https://example.invalid/fhir"),
               class = "fhirbuild_serialization_error")
  scan <- function(subject) fhirbuild:::inspect_graph(list(
    list(resourceType = "Encounter", id = "e", subject = subject)), "allow_external")
  expect_error(scan(list(reference = "Patient/p/_history/1", type = "Group")),
               class = "fhirbuild_reference_error")
  expect_error(scan(list(reference = "Patient/p/_history/1\n")),
               class = "fhirbuild_reference_error")
})
