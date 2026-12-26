fixture_hl7v2 <- function(event = "A01", class = "I") {
  paste0(paste(c(
    paste0("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^",
           event, "^ADT_A01|DEMO-MSG|T|2.5.1"),
    paste0("EVN|", event, "|20261226"),
    "PID|1||DEMO-P^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F",
    paste0("PV1|", paste(c("1", class, rep("", 16), "DEMO-V^^^DEMO^VN"), collapse = "|"))
  ), collapse = "\r"), "\r")
}

test_that("unsupported version and input fail before invoking any native executable", {
  code <- function(expr) tryCatch(force(expr), fhirbuild_hl7v2_error = function(e) e$code)
  expect_identical(code(build_hl7v2("ignored", "missing", "6.0.0-snapshot1")), "unsupported_target")
  expect_identical(code(build_hl7v2("ignored", "missing", "5.0.0")), "unsupported_target")
  expect_identical(code(build_hl7v2(raw(1048577L), "missing")), "input_limit")
  expect_identical(code(build_hl7v2("ignored", "missing")), "runner_unavailable")
})

test_that("installed R API invokes real opt-in Rust runner and verifies graph", {
  runner <- Sys.getenv("FHIRBUILD_NATIVE_RUNNER")
  skip_if(!nzchar(runner), "Native runner was not explicitly configured")
  a <- build_hl7v2(fixture_hl7v2(), runner)
  expect_identical(a$target, "4.0.1")
  p <- a$bundle$entry[[1L]]$resource
  e <- a$bundle$entry[[2L]]$resource
  expect_identical(p$name[[1L]]$family, "Demo|Family")
  expect_identical(p$birthDate, "2000-02-29")
  expect_identical(e$status, "in-progress")
  expect_identical(e$class$code, "IMP")
  expect_identical(e$subject$reference, "Patient/DEMO-P")
  expect_identical(a$bundle$entry[[1L]]$fullUrl,
                   paste0("https://example.invalid/fhir/", e$subject$reference))
  expect_identical(a, build_hl7v2(charToRaw(fixture_hl7v2()), runner))
  b <- build_hl7v2(fixture_hl7v2("A04", "O"), runner)
  expect_identical(b$bundle$entry[[2L]]$resource$status, "planned")
  expect_identical(b$bundle$entry[[2L]]$resource$class$code, "AMB")
  expect_identical(b$unmapped, list())
  bad <- sub("20000229", "19000229", fixture_hl7v2())
  err <- tryCatch(build_hl7v2(bad, runner), fhirbuild_hl7v2_error = identity)
  expect_s3_class(err, "fhirbuild_hl7v2_error")
  expect_identical(err$code, "invalid_date")
  expect_identical(err$segment, "PID")
  expect_identical(err$field, 7L)
  expect_false(grepl("DEMO-P|DemoGiven|19000229", conditionMessage(err)))
  err <- tryCatch(build_hl7v2(sub("A01", "A03", fixture_hl7v2()), runner),
                  fhirbuild_hl7v2_error = identity)
  expect_identical(err$code, "unsupported_event")
  expect_error(build_hl7v2(fixture_hl7v2(), runner, "6.0.0-snapshot1"),
               class = "fhirbuild_hl7v2_error")
  # Independent R-layer rejection of an altered contract, no binary tampering
  b$bundle$entry[[2L]]$resource$subject$reference <- "Patient/DEMO-MISSING"
  expect_error(fhirbuild:::hl7v2_validate(b[setdiff(names(b), "json")], "synthetic-adt-v1"),
               class = "fhirbuild_hl7v2_error")
})
