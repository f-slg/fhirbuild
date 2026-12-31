test_that("additional release-specific Patient/Observation subset uses real exact snapshots", {
  v <- Sys.getenv("FHIRBUILD_CORE_VERSION")
  dir <- Sys.getenv("FHIRBUILD_CORE_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!v %in% c("1.0.2","3.0.2","4.3.0","6.0.0-snapshot1") ||
            !nzchar(dir) || !nzchar(pin))
  m <- build_core_model(dir,v,pin,max_cached=4L)
  pat <- list(resourceType="Patient",id="DEMO-P",active=TRUE,
             gender="unknown",birthDate="2000-02-29")
  obs <- list(resourceType="Observation",id="DEMO-O",status="final",
              code=list(text="Synthetic observation"),valueString="Demo value")
  # Use actual release differences; no translated/relabelled resource.
  if (v=="1.0.2") obs$comments <- "Demo legacy comment"
  if (v=="3.0.2") {obs$valueString <- NULL;obs$valueBoolean <- TRUE;obs$comment <- "Demo STU3 comment"}
  if (v=="4.3.0") {obs$valueString <- NULL;obs$valueInteger <- 3L}
  if (v=="6.0.0-snapshot1") {
    obs$valueString <- NULL
    obs$organizer <- TRUE
    obs$status <- "in-process"
    obs$statusReason <- list(text="Synthetic pending")
  }
  for (x in list(pat,obs)) {
    y <- build_structural(m,x)
    expect_true(y$accepted)
    expect_identical(y$resource,x)
    expect_identical(y$version,v)
    expect_true(any(y$diagnostics$check=="release_scope"))
    expect_true(any(y$diagnostics$check=="FHIRPath_invariants" &
                      y$diagnostics$status=="not_evaluated"))
    if (v=="6.0.0-snapshot1") expect_true(any(y$diagnostics$status=="experimental"))
  }
  code <- function(x) tryCatch(build_structural(m,x),fhirbuild_assembly_error=function(e)e$code)
  bad <- obs;bad$status <- NULL
  expect_identical(code(bad),"cardinality")
  bad <- obs;bad$code <- NULL
  expect_identical(code(bad),"cardinality")
  bad <- obs;bad$status <- "not-an-observation-status"
  expect_identical(code(bad),"code_not_allowed")
  bad <- pat;bad$birthDate <- "2026-02-30"
  expect_identical(code(bad),"invalid_primitive")
  bad <- obs;bad$code <- list(coding=list(list(system="https://example.invalid",code="DEMO")))
  expect_identical(code(bad),"unsupported_release_datatype")
  bad <- pat;bad$name <- list(list(family="Demo"))
  expect_identical(code(bad),"unsupported_release_field")
  bad <- list(resourceType="Encounter",id="DEMO-E",status="planned")
  expect_identical(code(bad),"unsupported_release_resource")
  if (v=="1.0.2") {
    bad <- obs;bad$valueString <- NULL;bad$valueBoolean <- TRUE
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$status <- "corrected"
    expect_identical(code(bad),"code_not_allowed")
    bad <- obs;bad$comments <- NULL;bad$comment <- "wrong release"
    expect_identical(code(bad),"unknown_element")
    # Legacy Attachment exists but is not an implemented adapter.
    bad <- obs;bad$valueString <- NULL;bad$valueAttachment <- list(contentType="text/plain")
    expect_identical(code(bad),"unsupported_release_field")
  }
  if (v=="3.0.2") {
    bad <- obs;bad$comment <- NULL;bad$comments <- "wrong release"
    expect_identical(code(bad),"unknown_element")
    changed <- obs;changed$status <- "corrected"
    expect_true(build_structural(m,changed)$accepted)
    bad <- obs;bad$valueInteger <- 1L
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$valueString <- "also"
    expect_identical(code(bad),"choice_cardinality")
  }
  if (v=="4.3.0") {
    bad <- obs;bad$comment <- "wrong release"
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$valueInteger <- NULL;bad$valueAttachment <- list(contentType="text/plain")
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$organizer <- TRUE
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$valueBoolean <- TRUE
    expect_identical(code(bad),"choice_cardinality")
  }
  if (v=="6.0.0-snapshot1") {
    bad <- obs;bad$organizer <- list(TRUE)
    expect_identical(code(bad),"invalid_primitive")
    bad <- obs;bad$statusReason <- list(list(text="bad array"))
    expect_identical(code(bad),"unsupported_release_datatype")
    bad <- obs;bad$comment <- "wrong release"
    expect_identical(code(bad),"unknown_element")
    bad <- obs;bad$status <- "finished"
    expect_identical(code(bad),"code_not_allowed")
  }
  # All releases still reject partial output in non-strict mode.
  bad <- pat;bad$unknown <- "do not emit"
  fail <- build_structural(m,bad,strict=FALSE)
  expect_false(fail$accepted)
  expect_null(fail$resource)
  el <- build_core_elements(m,"Observation")$elements
  status <- el[el$path=="Observation.status",]
  expect_identical(status$min,1L)
  expect_identical(status$max,"1")
  msg <- switch(v,"1.0.2"="comments; no boolean value; corrected status rejected",
    "3.0.2"="comment; boolean value, no integer choice, corrected status",
    "4.3.0"="integer/boolean choices; no comment, Attachment or organizer",
    "6.0.0-snapshot1"="experimental organizer/statusReason/in-process")
  message("Exact ",v," two synthetic resources verified; ",msg)
})
