# Original toy evidence. No assertion that HL7 Validator ran on these fixtures.
out_bytes <- function(x) charToRaw(as.character(jsonlite::toJSON(x, auto_unbox=TRUE,
                                                       null="null", digits=NA)))
out_hash <- function(x) digest::digest(x,algo="sha256",serialize=FALSE)
out_fixture <- function() {
  p <- list(resourceType="Patient",id="DEMO-P")
  o <- list(resourceType="Observation",id="DEMO-O",status="final",
            code=list(text="Synthetic"),subject=list(reference="Patient/DEMO-P"))
  entry <- function(x) list(fullUrl=paste0("https://example.invalid/fhir/",x$resourceType,"/",x$id),
                           resource=x)
  list(b=list(resourceType="Bundle",type="collection",entry=list(entry(p),entry(o))),
       o=list(resourceType="OperationOutcome",issue=list(
          list(severity="information",code="informational",diagnostics="Toy only"))))
}
out_call <- function(b=NULL,o=NULL,edit_manifest=identity,expected=NULL,
                     stale_input=FALSE,stale_outcome=FALSE) {
  f <- out_fixture()
  b <- if(is.null(b)) out_bytes(f$b) else if(is.raw(b)) b else out_bytes(b)
  o <- if(is.null(o)) out_bytes(f$o) else if(is.raw(o)) o else out_bytes(o)
  m <- list(contract="offline-r4-outcome-v1",fixture_kind="synthetic-toy",fhir_version="4.0.1",
            model_manifest_sha256="610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245",
            validator=list(engine="synthetic-toy",version="1",artifact_sha256=strrep("a",64),
                           configuration_sha256=strrep("b",64)),
            input_sha256=if(stale_input) out_hash(out_bytes(f$b)) else out_hash(b),
            outcome_sha256=if(stale_outcome) out_hash(out_bytes(f$o)) else out_hash(o))
  m <- out_bytes(edit_manifest(m))
  build_outcome_report(b,o,m,if(is.null(expected))out_hash(m) else expected)
}
out_refused <- function(...) expect_error(out_call(...),class="fhirbuild_outcome_error")

test_that("toy evidence graph, severities and original diagnostics are retained", {
  skip_if_not_installed("digest")
  f <- out_fixture()
  a <- out_call()
  expect_identical(a$state,"no_reported_errors")
  expect_true(a$closed_literal_graph)
  expect_identical(a$counts,c(fatal=0L,error=0L,warning=0L,information=1L))
  expect_identical(a$original_outcome_bytes,out_bytes(f$o))
  expect_identical(a$outcome,f$o)
  expect_identical(a$evidence_status,"synthetic_toy")
  expect_false(a$execution_verified || a$clinical_validation || a$remote_writes)
  f$o$issue <- list(list(severity="warning",code="not-found",
                         diagnostics="Unresolved toy note",expression=list("Observation.subject")),
                    list(severity="error",code="required",details=list(text="Toy required")),
                    list(severity="fatal",code="structure"),
                    list(severity="information",code="informational"))
  a <- out_call(o=f$o)
  expect_identical(a$state,"quarantine")
  expect_identical(a$counts,c(fatal=1L,error=1L,warning=1L,information=1L))
  expect_identical(a$issues,f$o$issue)
  expect_identical(a$issue_index$code,c("not-found","required","structure","informational"))
  f$o$issue <- f$o$issue[1L]
  expect_identical(out_call(o=f$o)$state,"review_warnings")
})

test_that("stale wrong or changed input and outcome cannot be paired", {
  skip_if_not_installed("digest")
  f <- out_fixture(); f$b$entry[[1]]$resource$active <- TRUE
  out_refused(b=f$b,stale_input=TRUE)
  f$o$issue[[1]]$diagnostics <- "different output"
  out_refused(o=f$o,stale_outcome=TRUE)
  out_refused(expected=strrep("f",64))
  out_refused(edit_manifest=function(m){m$fhir_version<-"5.0.0";m})
  out_refused(edit_manifest=function(m){m$model_manifest_sha256<-strrep("f",64);m})
  out_refused(edit_manifest=function(m){m$validator$configuration_sha256<-"unknown";m})
  out_refused(edit_manifest=function(m){m$fixture_kind<-"official-offline-artifact";m})
  # A correctly shaped but caller-created official claim is NOT execution proof.
  a <- out_call(edit_manifest=function(m){
    m$fixture_kind<-"official-offline-artifact";m$validator$engine<-"HL7 Validator"
    m$validator$version<-"7.0.11"
    m$validator$artifact_sha256<-"db028266d7aab261abd72b586aa24e9846600e67f5337439d04a1e2d312ba4ec";m})
  expect_false(a$execution_verified)
  expect_identical(a$evidence_status,"caller_pinned_official_artifact_claim")
})

test_that("closed literal graph gate quarantines missing, external or invalid references", {
  skip_if_not_installed("digest")
  f <- out_fixture()
  f$b$entry[[2]]$resource$subject$reference <- "Patient/DEMO-MISSING"
  a <- out_call(b=f$b)
  expect_identical(a$state,"quarantine")
  expect_false(a$closed_literal_graph)
  expect_true("missing" %in% a$references$resolution)
  f$b$entry[[2]]$resource$subject$reference <- "https://example.invalid/other"
  a <- out_call(b=f$b)
  expect_identical(a$state,"quarantine")
  expect_true("external" %in% a$references$resolution)
  f$b$entry[[2]]$resource$subject$reference <- "Patient/DEMO-P"
  f$b$entry[[3]] <- f$b$entry[[1]]
  expect_identical(out_call(b=f$b)$state,"quarantine")
  f$b$entry[[3]] <- NULL
  f$b$entry[[1]]$fullUrl <- "https://example.invalid/fhir/Patient/DEMO-OTHER"
  out_refused(b=f$b)
  f <- out_fixture(); f$b$type <- "transaction"
  out_refused(b=f$b)
})

test_that("literal JSON bounds and issue contract fail closed", {
  skip_if_not_installed("digest")
  f <- out_fixture()
  bad <- c(
    '{"resourceType":"OperationOutcome","issue":[]}',
    '{"resourceType":"OperationOutcome","issue":{}}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"success","code":"informational"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"warning","code":"unknown-code"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"warning","severity":"fatal","code":"required"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"warning","\\u0073everity":"fatal","code":"required"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":null,"code":"required"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required","modifierExtension":[]}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required","expression":"Patient"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required","unknownField":true}]}',
    '{"resourceType":"Patient","issue":[{"severity":"error","code":"required"}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required","diagnostics":17}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required","details":{"unknown":1}}]}',
    '{"resourceType":"OperationOutcome","issue":[{"severity":"error","code":"required"}]} trailing',
    '{"resourceType":"OperationOutcome","issue":[{"code":"required"}]}',
    'https://example.invalid/outcome.json',
    tempfile(fileext=".json"))
  for (x in bad) out_refused(o=charToRaw(x))
  deep <- paste0('{"issue":',strrep("[",50),"0",strrep("]",50),"}")
  out_refused(o=charToRaw(deep))
  out_refused(o=as.raw(rep(32L,1024L*1024L+1L)))
  txt <- '{"resourceType":"OperationOutcome","issue":[{"severity":"warning","code":"value","diagnostics":"literal { [ } ] \\"quote\\""}]}'
  expect_identical(out_call(o=charToRaw(txt))$state,"review_warnings")
})
