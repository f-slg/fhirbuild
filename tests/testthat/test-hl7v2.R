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
  pin <- if (.Platform$OS.type=="windows") digest::digest(runner,file=TRUE,algo="sha256") else NULL
  run <- function(msg) build_hl7v2(msg,runner,runner_sha256=pin)
  a <- run(fixture_hl7v2())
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
  expect_identical(a, run(charToRaw(fixture_hl7v2())))
  b <- run(fixture_hl7v2("A04", "O"))
  expect_identical(b$bundle$entry[[2L]]$resource$status, "planned")
  expect_identical(b$bundle$entry[[2L]]$resource$class$code, "AMB")
  expect_identical(b$unmapped, list())
  bad <- sub("20000229", "19000229", fixture_hl7v2())
  err <- tryCatch(run(bad), fhirbuild_hl7v2_error = identity)
  expect_s3_class(err, "fhirbuild_hl7v2_error")
  expect_identical(err$code, "invalid_date")
  expect_identical(err$segment, "PID")
  expect_identical(err$field, 7L)
  expect_false(grepl("DEMO-P|DemoGiven|19000229", conditionMessage(err)))
  err <- tryCatch(run(sub("A01", "A03", fixture_hl7v2())),
                  fhirbuild_hl7v2_error = identity)
  expect_identical(err$code, "unsupported_event")
  expect_error(build_hl7v2(fixture_hl7v2(), runner, "6.0.0-snapshot1"),
               class = "fhirbuild_hl7v2_error")
  # Independent R-layer rejection of an altered contract, no binary tampering
  b$bundle$entry[[2L]]$resource$subject$reference <- "Patient/DEMO-MISSING"
  expect_error(fhirbuild:::hl7v2_validate(b[setdiff(names(b), c("json","runner_sha256"))], "synthetic-adt-v1", b$input_sha256),
               class = "fhirbuild_hl7v2_error")
})

test_that("literal JSON, runner pin, and input binding fail closed", {
  file <- tempfile()
  on.exit(unlink(file))
  writeLines('{"error":"invalid_date"}',file)
  expect_error(fhirbuild:::hl7v2_json(file), class="fhirbuild_hl7v2_error")
  expect_error(fhirbuild:::hl7v2_json("https://example.invalid/never-read.json"),
               class="fhirbuild_hl7v2_error")
  code <- function(e) tryCatch(force(e), fhirbuild_hl7v2_error=function(x) x$code)
  expect_identical(code(fhirbuild:::hl7v2_runner_error(file)), "runner_failed")
  expect_identical(code(fhirbuild:::hl7v2_runner_error("https://example.invalid/never-read.json")), "runner_failed")
  runner <- Sys.getenv("FHIRBUILD_NATIVE_RUNNER")
  skip_if(!nzchar(runner), "Native runner not configured")
  skip_if(!.Platform$OS.type %in% c("unix","windows"))
  pin <- if(.Platform$OS.type=="windows") digest::digest(runner,file=TRUE,algo="sha256") else NULL
  a <- build_hl7v2(fixture_hl7v2(), runner,runner_sha256=pin)
  expect_identical(a$input_sha256,digest::digest(charToRaw(fixture_hl7v2()),
                                              algo="sha256",serialize=FALSE))
  expect_identical(a$runner_sha256,digest::digest(runner,algo="sha256",file=TRUE))
  expect_identical(build_hl7v2(fixture_hl7v2(),runner,
    runner_sha256=a$runner_sha256),a)
  expect_identical(code(build_hl7v2(fixture_hl7v2(),runner,
    runner_sha256=strrep("0",64))),"runner_hash_mismatch")
  # Deliberately faulty test runner returns a stale, otherwise internally valid
  # response from message A when called with message B.
  msg_b <- sub("DEMO-P","DEMO-P2",fixture_hl7v2(),fixed=TRUE)
  altered <- a[setdiff(names(a),c("json","runner_sha256"))]
  altered$input_sha256 <- digest::digest(charToRaw(msg_b),algo="sha256",serialize=FALSE)
  counterfeit <- as.character(jsonlite::toJSON(altered,auto_unbox=TRUE,null="null"))
  if (.Platform$OS.type=="windows") {
    expect_identical(code(build_hl7v2(fixture_hl7v2(),runner)),"runner_pin_required")
    execute <- function(payload) windows_faulty_runner(payload,fn=function(exe,sha)
      code(build_hl7v2(msg_b,exe,runner_sha256=sha)))
    expect_identical(execute(a$json),"runner_input_mismatch")
    expect_identical(execute(counterfeit),"runner_source_contract_failure")
  } else {
    stale <- tempfile()
    on.exit(unlink(stale),add=TRUE)
    writeLines(c("#!/bin/sh", "cat <<'END_NATIVE_FIXTURE'",
                 trimws(a$json), "END_NATIVE_FIXTURE"),stale)
    Sys.chmod(stale,"0700")
    expect_identical(code(build_hl7v2(msg_b,stale)),"runner_input_mismatch")
    writeLines(c("#!/bin/sh","cat <<'END_NATIVE_FIXTURE'",counterfeit,
                 "END_NATIVE_FIXTURE"),stale)
    expect_identical(code(build_hl7v2(msg_b,stale)),"runner_source_contract_failure")
  }
  # Counterfeit given-name object cannot pass the R contract even if its value is valid.
  altered <- a[setdiff(names(a),c("json","runner_sha256"))]
  altered$bundle$entry[[1L]]$resource$name[[1L]]$given <- list(invalid="DemoGiven")
  expect_identical(code(fhirbuild:::hl7v2_validate(altered,"synthetic-adt-v1",a$input_sha256)),
                   "runner_contract_failure")
  # Name change while retaining exact original input digest fails source check.
  changed <- a[setdiff(names(a),c("json","runner_sha256"))]
  changed$bundle$entry[[1L]]$resource$name[[1L]]$given <- list("DemoOther")
  expect_identical(code(fhirbuild:::hl7v2_source_check(charToRaw(fixture_hl7v2()),changed)),
                   "runner_source_contract_failure")
  changed$bundle$entry[[1L]]$resource$name[[1L]]$given <- list("DemoGiven")
  changed$bundle$entry[[1L]]$resource$name[[1L]]$family <- "DemoOther"
  expect_identical(code(fhirbuild:::hl7v2_source_check(charToRaw(fixture_hl7v2()),changed)),
                   "runner_source_contract_failure")
})
