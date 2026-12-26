test_that("structural assembly rejects malformed mode and unsupported versions", {
  expect_error(build_structural(list(),list(),strict=NA),class="fhirbuild_assembly_error")
  expect_error(build_structural(list(),list()),class="fhirbuild_assembly_error")
})

test_that("shared exact R4/R5 model enables six bounded synthetic resource cases", {
  v <- Sys.getenv("FHIRBUILD_CORE_VERSION")
  directory <- Sys.getenv("FHIRBUILD_CORE_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!v %in% c("4.0.1","5.0.0") || !nzchar(directory) || !nzchar(pin))
  model <- build_core_model(directory,v,pin,max_cached=8L)
  coding <- list(system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="AMB")
  pat <- list(resourceType="Patient",id="DEMO-P",active=TRUE,gender="unknown",
    birthDate="2000-02-29",name=list(list(family="Demo",given=list("Fiction"))),
    identifier=list(list(system="https://example.invalid/id",value="DEMO-P")))
  obs <- list(resourceType="Observation",id="DEMO-O",status="final",
    code=list(text="Synthetic observation"),subject=list(reference="Patient/DEMO-P"),
    component=list(list(code=list(text="Synthetic component"),valueInteger=7L)))
  enc <- list(resourceType="Encounter",id="DEMO-E",status="in-progress",
    subject=list(reference="Patient/DEMO-P"),
    class=if (v=="4.0.1") coding else list(list(coding=list(coding))))
  imm <- list(resourceType="Immunization",id="DEMO-I",status="completed",
    vaccineCode=list(text="Synthetic vaccine"),patient=list(reference="Patient/DEMO-P"),
    occurrenceDateTime="2026-12-26T10:00:00Z")
  org <- list(resourceType="Organization",id="DEMO-ORG",active=TRUE,name="Demo Organization",
    identifier=list(list(system="https://example.invalid/org",value="DEMO-ORG")))
  report <- list(resourceType="DiagnosticReport",id="DEMO-D",status="final",
    code=list(text="Synthetic report"),result=list(list(reference="Observation/DEMO-O")))
  for (x in list(pat,obs,enc,imm,org,report)) {
    a <- build_structural(model,x)
    expect_true(a$accepted,info=x$resourceType)
    expect_identical(a$resource,x,info=x$resourceType)
    expect_identical(a$version,v)
    expect_true(any(a$diagnostics$check=="FHIRPath_invariants" &
      a$diagnostics$status=="not_evaluated"))
  }
  json <- '{"resourceType":"Patient","id":"DEMO-P","active":true}'
  expect_true(build_structural(model,json)$accepted)
  code <- function(e) tryCatch(force(e),fhirbuild_assembly_error=function(x) x$code)
  bad <- obs; bad$component[[1L]]$code <- NULL
  expect_identical(code(build_structural(model,bad)),"cardinality")
  bad <- obs; bad$component[[1L]]$valueString <- "also"
  expect_identical(code(build_structural(model,bad)),"choice_cardinality")
  bad <- obs; bad$subject$reference <- "Device/DEMO-D"
  # Device is valid Observation subject, test explicitly disallowed Binary instead.
  bad$subject$reference <- "Binary/DEMO-B"
  expect_identical(code(build_structural(model,bad)),"reference_target_mismatch")
  bad <- imm; bad$patient$reference <- "Observation/DEMO-O"
  expect_identical(code(build_structural(model,bad)),"reference_target_mismatch")
  bad <- imm; bad$occurrenceString <- "also"
  expect_identical(code(build_structural(model,bad)),"choice_cardinality")
  bad <- imm; bad$status <- "completed-incorrect"
  expect_identical(code(build_structural(model,bad)),"code_not_allowed")
  bad <- pat; bad$active <- "true"
  expect_identical(code(build_structural(model,bad)),"invalid_primitive")
  bad <- pat; bad$name[[1L]]$given <- list(foo="Fiction")
  expect_identical(code(build_structural(model,bad)),"array_cardinality")
  bad <- pat; bad$extension <- list(list(url="https://example.invalid/ext",valueString="x"))
  expect_identical(code(build_structural(model,bad)),"unsupported_type")
  bad <- pat; bad$unknown <- "not emitted"
  expect_identical(code(build_structural(model,bad)),"unknown_element")
  rejected <- build_structural(model,bad,strict=FALSE)
  expect_false(rejected$accepted);expect_null(rejected$resource)
  expect_true(any(rejected$diagnostics$reason=="unknown_element"))
  bad <- enc
  bad$status <- if (v=="4.0.1") "completed" else "finished"
  expect_identical(code(build_structural(model,bad)),"code_not_allowed")
  bad <- report; bad$result[[1L]]$reference <- "https://example.invalid/Observation/DEMO-O"
  expect_identical(code(build_structural(model,bad)),"unsupported_reference")
  bad <- obs; bad$component[[1L]]$valueInteger <- 7.5
  expect_identical(code(build_structural(model,bad)),"invalid_primitive")
  expect_identical(code(build_structural(model,"https://example.invalid/fhir")),"invalid_json_literal")
  expect_identical(code(build_structural(model,'{"resourceType":"Patient","id":"DEMO-P","id":"DEMO-Q"}')),"invalid_object")
  message("Six explicit resource fixtures tested on ",v,
          "; source structure/cardinality only; no clinical/profile conformance.")
})
