test_that("unsupported models, versions, and untrusted archive fail closed", {
  code <- function(e) tryCatch(force(e), fhirbuild_model_error = function(e) e$code)
  expect_identical(code(build_versioned("Patient", list(id="DEMO-P"), "6.0.0-snapshot1", "missing")), "unsupported_version")
  expect_identical(code(build_versioned("Bundle", list(id="DEMO-B"), "4.0.1", "missing")), "unsupported_resource")
  expect_identical(code(build_versioned("Patient", list(id="DEMO-P"), "4.0.1", "missing")), "model_unavailable")
  skip_if_not_installed("digest")
  tmp <- tempfile()
  on.exit(unlink(tmp))
  writeBin(charToRaw("not a model archive"), tmp)
  expect_identical(code(build_versioned("Patient", list(id="DEMO-P"), "4.0.1", tmp)), "model_hash_mismatch")
})

test_that("same construction explicitly checked against R4 and R5 official snapshots", {
  paths <- c("4.0.1"=Sys.getenv("FHIRBUILD_R4_ARCHIVE"),"5.0.0"=Sys.getenv("FHIRBUILD_R5_ARCHIVE"))
  skip_if(any(!nzchar(paths)), "Exact model archives not explicitly provided")
  code <- function(e) tryCatch(force(e), fhirbuild_model_error = function(e) e$code)
  p <- list(id="DEMO-P", active=TRUE, birthDate="2000-02-29", gender="unknown")
  o <- list(id="DEMO-O", status="final", code=list(text="Synthetic observation"),
            valueString="Demo result")
  for (v in names(paths)) {
    model <- paths[[v]]
    a <- build_versioned("Patient", p, v, model)
    expect_identical(a$version, v)
    expect_identical(a$resource, c(list(resourceType="Patient"), p))
    b <- build_versioned("Observation", o, v, model)
    expect_identical(b$resource, c(list(resourceType="Observation"), o))
    expect_identical(code(build_versioned("Observation", o[names(o)!="status"], v, model)), "cardinality")
    expect_identical(code(build_versioned("Observation", o[names(o)!="code"], v, model)), "cardinality")
    expect_identical(code(build_versioned("Observation", c(o,list(valueBoolean=TRUE)), v, model)), "cardinality")
    expect_identical(code(build_versioned("Patient", list(id="DEMO-P", active=1L), v, model)), "invalid_value")
    expect_identical(code(build_versioned("Patient", list(id="DEMO-P", birthDate="2026-02-30"), v, model)), "invalid_value")
    expect_identical(code(build_versioned("Observation", list(id="DEMO-O",status="final",code=list(coding=list())), v, model)), "invalid_value")
  }
  # R5 adds Attachment to Observation.value[x]; R4 does not. R5 recognizes
  # the legal choice, but explicit complex adapter is not implemented.
  a <- o[names(o)!="valueString"]
  a$valueAttachment <- list(contentType="text/plain")
  expect_identical(code(build_versioned("Observation", a, "4.0.1", paths[["4.0.1"]])), "unknown_element")
  expect_identical(code(build_versioned("Observation", a, "5.0.0", paths[["5.0.0"]])), "unsupported_type")
  expect_identical(code(build_versioned("Patient", p, "4.0.1", paths[["5.0.0"]])), "model_hash_mismatch")
})
