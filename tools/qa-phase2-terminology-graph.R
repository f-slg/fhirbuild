# QA-only independent integration across exact package pins, not a package API.
library(fhirbuild)
library(fhircore)
library(testthat)
stopifnot(as.character(packageVersion("fhircore"))=="0.1.0.9000",
          as.character(packageVersion("fhirbuild"))=="0.3.0.9000",
          as.character(packageVersion("fhirviews"))=="0.6.0.9000")
bytes <- function(x) charToRaw(as.character(jsonlite::toJSON(x,auto_unbox=TRUE,null="null",digits=NA)))
sha <- function(x) digest::digest(x,algo="sha256",serialize=FALSE)
src <- "https://example.invalid/toy/code"
tgt <- "https://example.invalid/toy/target"
unit <- "https://example.invalid/toy/unit"
vs <- "https://example.invalid/toy/obs-vs"
uv <- "https://example.invalid/toy/unit-vs"
cm <- "https://example.invalid/toy/map"
system_artifact <- function(url,codes,content="complete") list(resourceType="CodeSystem",
  url=url,version="1",status="active",caseSensitive=TRUE,content=content,
  concept=lapply(codes,function(code) list(code=code)))
valueset_artifact <- function(url,system,codes) list(resourceType="ValueSet",url=url,
  version="1",status="active",compose=list(include=list(list(system=system,version="1",
  concept=lapply(codes,function(code) list(code=code))))))
map_artifact <- function(ambiguous=FALSE) list(resourceType="ConceptMap",url=cm,
  version="1",status="active",group=list(list(source=src,sourceVersion="1",
    target=tgt,targetVersion="1",element=list(list(code="DEMO-LAB",target=
      if(ambiguous)list(list(code="DEMO-X",equivalence="equivalent"),
                        list(code="DEMO-Y",equivalence="equivalent"))
      else list(list(code="DEMO-X",equivalence="equivalent")))))))
context <- function(ambiguous=FALSE,fragment=FALSE) core_terminology_open(
  code_systems=lapply(list(system_artifact(src,c("DEMO-LAB","DEMO-OTHER"),
                                           if(fragment)"fragment" else "complete"),
                           system_artifact(tgt,c("DEMO-X","DEMO-Y")),
                           system_artifact(unit,c("DEMO-UNIT","DEMO-OTHER-UNIT"))),bytes),
  value_sets=lapply(list(valueset_artifact(vs,src,"DEMO-LAB"),
                          valueset_artifact(uv,unit,"DEMO-UNIT")),bytes),
  concept_maps=list(bytes(map_artifact(ambiguous))))
make_bundle <- function(code="DEMO-LAB",version="1",u="DEMO-UNIT",system=src,
                        patient="DEMO-P") {
  p <- build_source(data.frame(id="DEMO-P"),build_mapping("Patient",fields=c(id="id")))
  o <- build_source(data.frame(id="DEMO-O",patient=patient,
    quantity="12.00",code=code,version=version,u=u,system=system),
    build_mapping("Observation",fields=c(id="id","subject.reference"="patient",
      "valueQuantity.value"="quantity","code.coding[0].system"="system",
      "code.coding[0].version"="version","code.coding[0].code"="code",
      "valueQuantity.code"="u"),
      constants=list(status="final","valueQuantity.system"=unit,
                     "valueQuantity.unit"="Synthetic unit label"),
      references=c("subject.reference"="Patient")))
  g <- build_graph(list(patient=p,observation=o))
  charToRaw(build_bundle_json(g,"collection",base_url="https://example.invalid/fhir"))
}
# Explicit toy membership/map check against the exact serialized Bundle only.
# Never infer unit version from a FHIR R4 Quantity: it has no version field.
gate <- function(wire,h,expected_context,unit_version="1") {
  m <- core_terminology_manifest(h)
  if(!identical(m$context_fingerprint,expected_context)) stop("context_pin_mismatch")
  b <- jsonlite::parse_json(rawToChar(wire),simplifyVector=FALSE)
  o <- Filter(function(e) identical(e$resource$resourceType,"Observation"),b$entry)
  stopifnot(length(o)==1L,length(o[[1]]$resource$code$coding)==1L)
  r <- o[[1]]$resource
  c <- r$code$coding[[1]]
  q <- r$valueQuantity
  member <- core_terminology_member(h,vs,"1",c$system,c$version,c$code)
  unit_member <- core_terminology_member(h,uv,"1",q$system,unit_version,q$code)
  mapping <- core_terminology_map(h,cm,"1",c$system,c$version,c$code,tgt,"1")
  allowed <- isTRUE(member$membership) && isTRUE(unit_member$membership) &&
    identical(mapping$status,"mapped_explicit")
  # This locally authored toy report describes the QA policy, not a validator outcome.
  # Include three independent statuses even when one fails; no severity suppression.
  diagnostics <- function(status,ok) list(severity=if(ok)"information" else "error",
     code=if(ok)"informational" else "code-invalid",diagnostics=paste("Toy policy",status))
  out <- bytes(list(resourceType="OperationOutcome",issue=list(
    diagnostics(member$status,isTRUE(member$membership)),
    diagnostics(unit_member$status,isTRUE(unit_member$membership)),
    diagnostics(mapping$status,identical(mapping$status,"mapped_explicit")))))
  config <- bytes(list(context=expected_context,unit_version=unit_version,
                       source_valueset=list(url=vs,version="1"),
                       unit_valueset=list(url=uv,version="1"),
                       conceptmap=list(url=cm,version="1"),target=list(system=tgt,version="1")))
  e <- bytes(list(contract="offline-r4-outcome-v1",fixture_kind="synthetic-toy",
    fhir_version="4.0.1",model_manifest_sha256=
      "610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245",
    input_sha256=sha(wire),outcome_sha256=sha(out),
    validator=list(engine="synthetic-toy",version="1",
                   artifact_sha256=sha(charToRaw("toy-qa-policy-v1")),configuration_sha256=sha(config))))
  report <- build_outcome_report(wire,out,e,sha(e))
  list(allowed=allowed,member=member,unit_member=unit_member,mapping=mapping,
       original_coding=c,original_quantity=q,unit_version=unit_version,
       terminology_manifest=m,config_sha256=sha(config),report=report,
       input_sha256=sha(wire),raw=wire)
}
h <- context()
pin <- core_terminology_manifest(h)$context_fingerprint
wire <- make_bundle()
a <- gate(wire,h,pin)
test_that("closed graph and exact synthetic terminology context agree without rewriting source",{
  expect_true(a$allowed)
  expect_identical(a$member$status,"member")
  expect_identical(a$unit_member$status,"member")
  expect_identical(a$mapping$status,"mapped_explicit")
  expect_identical(a$mapping$target_code,"DEMO-X")
  expect_identical(a$original_coding$code,"DEMO-LAB")
  expect_identical(a$original_coding$version,"1")
  expect_identical(a$original_coding$system,src)
  expect_identical(a$original_quantity$code,"DEMO-UNIT")
  expect_false("version" %in% names(a$original_quantity))
  expect_identical(a$unit_version,"1")
  expect_identical(a$report$state,"no_reported_errors")
  expect_true(a$report$closed_literal_graph)
  expect_identical(a$report$counts,c(fatal=0L,error=0L,warning=0L,information=3L))
  expect_identical(a$report$input_sha256,sha(wire))
  expect_identical(a$report$provenance$validator$configuration_sha256,a$config_sha256)
  expect_identical(a$terminology_manifest$context_fingerprint,pin)
  expect_equal(nrow(a$terminology_manifest$artifacts),6L)
  expect_identical(a$raw,wire)
  expect_false(a$report$clinical_validation || a$report$execution_verified)
  expect_identical(gate(wire,h,pin)$report$manifest_sha256,a$report$manifest_sha256)
  expect_match(rawToChar(wire),'"value":[[:space:]]*12[.]00')
})
test_that("invalid/unknown/nonmember/ambiguous or wrong-version policies refuse explicitly",{
  f <- function(w,ctx=h,p=pin,uversion="1") gate(w,ctx,p,uversion)
  cases <- list(
    list(w=make_bundle(code="DEMO-BAD"),status="invalid_code",part="member"),
    list(w=make_bundle(code="DEMO-OTHER"),status="not_member",part="member"),
    list(w=make_bundle(version="9"),status="unknown_system_version",part="member"),
    list(w=make_bundle(system="https://example.invalid/unknown"),status="unknown_system_version",part="member"),
    list(w=make_bundle(u="DEMO-OTHER-UNIT"),status="not_member",part="unit_member"),
    list(w=make_bundle(u="DEMO-BAD-UNIT"),status="invalid_code",part="unit_member"))
  for(k in cases){
    r <- f(k$w)
    expect_false(r$allowed)
    expect_identical(r[[k$part]]$status,k$status)
    expect_identical(r$report$state,"quarantine")
    expect_true(r$report$counts["error"]>0L)
    expect_true(r$report$closed_literal_graph)
    expect_identical(r$raw,k$w)
  }
  r <- f(wire,uversion="9")
  expect_false(r$allowed);expect_identical(r$unit_member$status,"unknown_system_version")
  expect_false(identical(r$config_sha256,a$config_sha256))
  expect_identical(r$report$state,"quarantine")
  ambiguous <- context(ambiguous=TRUE)
  ap <- core_terminology_manifest(ambiguous)$context_fingerprint
  expect_error(f(wire,ambiguous,pin),"context_pin_mismatch")
  r <- f(wire,ambiguous,ap)
  expect_false(r$allowed);expect_identical(r$mapping$status,"ambiguous_mapping")
  expect_true(is.na(r$mapping$target_code));expect_equal(nrow(r$mapping$candidates),2L)
  expect_identical(r$report$state,"quarantine")
  expect_identical(r$input_sha256,a$input_sha256)
  expect_false(identical(r$report$manifest_sha256,a$report$manifest_sha256))
  incomplete <- context(fragment=TRUE)
  r <- f(make_bundle(code="DEMO-BAD"),incomplete,
         core_terminology_manifest(incomplete)$context_fingerprint)
  expect_false(r$allowed);expect_identical(r$member$status,"unknown_code")
  expect_identical(r$report$state,"quarantine")
  expect_error(make_bundle(patient="DEMO-MISSING"),class="fhirbuild_reference_error")
})
cat("TOY TERMINOLOGY_GRAPH: 2 resources, 1 local reference, 6 artifacts, exact input/config provenance; positive plus 9 policy refusals and dangling graph control; no clinical or standard vocabulary claim\n")
