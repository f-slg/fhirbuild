# Explicit fictional A01 fixture, not a normative HL7 example.
r5_adt_fixture <- function(event="A01",klass="I") {
  paste0(paste(c(
    paste0("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^",event,
           "^ADT_A01|DEMO-MSG|T|2.5.1"),
    paste0("EVN|",event,"|20261226"),
    "PID|1||DEMO-P^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F",
    paste0("PV1|",paste(c("1",klass,rep("",16),"DEMO-V^^^DEMO^VN"),collapse="|"))
  ),collapse="\r"),"\r")
}
r5_adt_context <- function() {
  skip_if_not_installed("fhircore");skip_if_not_installed("digest")
  path <- Sys.getenv("QA_R5_ADT_MODEL");pin<-Sys.getenv("QA_R5_ADT_CORE")
  runner <- Sys.getenv("QA_R5_ADT_RUNNER")
  skip_if(!nzchar(path)||!nzchar(pin)||!nzchar(runner),"exact R5 model and approved native runner required")
  stopifnot(file.exists(runner))
  list(model=build_core_model(path,"5.0.0",pin,
      expected_manifest="sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"),
       runner=runner,sha=digest::digest(runner,file=TRUE,algo="sha256"))
}
r5_adt_call <- function(q,msg=r5_adt_fixture(),target="5.0.0",pin=q$sha) {
  build_hl7v2_r5_adt(msg,q$model,q$runner,pin,target)
}
test_that("exact A01 R5 class shape, identity, provenance and target closure",{
  q<-r5_adt_context(); msg<-r5_adt_fixture()
  x<-r5_adt_call(q,msg)
  old<-build_hl7v2(msg,q$runner,runner_sha256=q$sha)
  hash<-function(x)digest::digest(x,algo="sha256",serialize=FALSE)
  expect_identical(x$target,"5.0.0")
  expect_identical(x$source_version,"2.5.1")
  expect_identical(x$mapping,"synthetic-adt-a01-r5-v1")
  expect_identical(x$source_bytes,charToRaw(msg))
  expect_identical(x$input_sha256,hash(charToRaw(msg)))
  expect_identical(x$intermediate_r4_sha256,hash(charToRaw(old$json)))
  expect_identical(x$target_bundle_sha256,hash(charToRaw(x$bundle_json)))
  expect_identical(x$model_manifest,q$model$manifest_fingerprint)
  expect_identical(x$provider_candidate_sha,q$model$candidate_sha)
  expect_identical(x$runner_sha256,q$sha)
  expect_identical(x$bundle$resourceType,"Bundle")
  expect_identical(x$bundle$type,"collection")
  expect_length(x$bundle$entry,2L)
  p<-x$bundle$entry[[1]]$resource;e<-x$bundle$entry[[2]]$resource
  expect_identical(p,old$bundle$entry[[1]]$resource)
  expect_identical(p$name[[1]]$family,"Demo|Family")
  expect_identical(e$id,"DEMO-V")
  expect_identical(e$status,"in-progress")
  expect_identical(e$class,list(list(coding=list(list(
    system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="IMP")))))
  expect_identical(old$bundle$entry[[2]]$resource$class,
    list(system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="IMP"))
  expect_identical(e$subject$reference,"Patient/DEMO-P")
  expect_identical(x$graph_status,"explicit_two_resource_local_reference_checked")
  expect_identical(vapply(x$bundle$entry,function(x)x$fullUrl,character(1)),
                   c("https://example.invalid/fhir/Patient/DEMO-P","https://example.invalid/fhir/Encounter/DEMO-V"))
  expect_identical(vapply(x$structural_evidence,function(x)x$status,character(1)),
                   c(Patient="supported_subset",Encounter="supported_subset"))
  expect_true("CodeableConcept"%in%names(x$structural_evidence$Encounter$datatype_fingerprints))
  expect_true(all(vapply(x$structural_evidence,function(x)grepl("^sha256:",x$definition_fingerprint),logical(1))))
  expect_true("terminology_not_evaluated"%in%x$structural_evidence$Encounter$conformance)
  expect_true("not_mapped"%in%x$ledger$status)
  expect_identical(x$transport_metadata_not_mapped,unlist(old$transportMetadataNotMapped,use.names=FALSE))
  expect_identical(x$official_validator,"not_run")
  expect_false(x$clinical_validation||x$remote_writes)
  expect_identical(jsonlite::parse_json(x$bundle_json,simplifyVector=FALSE),x$bundle)
  expect_identical(x,r5_adt_call(q,charToRaw(msg)))
  # Original synthetic fixture only; independent Validator reviewer may replay exact bytes.
  cat("R5_ADT_TARGET_SHA256",x$target_bundle_sha256,"\n")
  cat("R5_ADT_TARGET_BASE64",jsonlite::base64_enc(charToRaw(x$bundle_json)),"\n")
})
test_that("unsupported events versions source errors and wrong provider fail closed",{
  q<-r5_adt_context(); msg<-r5_adt_fixture()
  code<-function(expr)tryCatch(force(expr),fhirbuild_hl7v2_error=function(e)e$code)
  expect_identical(code(r5_adt_call(q,target="4.0.1")),"unsupported_target")
  expect_identical(code(r5_adt_call(q,target="6.0.0-snapshot1")),"unsupported_target")
  expect_identical(code(r5_adt_call(q,r5_adt_fixture("A04","O"))),"unsupported_r5_admission_event")
  expect_identical(code(r5_adt_call(q,sub("ADT^A01","ADT^A03",msg,fixed=TRUE))),"unsupported_event")
  expect_identical(code(r5_adt_call(q,sub("2.5.1","2.7",msg,fixed=TRUE))),"unsupported_version")
  expect_identical(code(r5_adt_call(q,sub("20000229","19000229",msg,fixed=TRUE))),"invalid_date")
  expect_identical(code(r5_adt_call(q,sub("DEMO-V","NOT-DEMO-V",msg,fixed=TRUE))),"unsupported_identifier")
  expect_error(r5_adt_call(q,c(charToRaw(msg),as.raw(0))),class="fhirbuild_hl7v2_error")
  expect_identical(code(r5_adt_call(q,raw(1048577L))),"input_limit")
  expect_identical(code(r5_adt_call(q,pin="wrong")),"runner_pin_required")
  expect_identical(code(r5_adt_call(q,pin=strrep("0",64))),"runner_hash_mismatch")
  tampered<-q;tampered$model$manifest_fingerprint<-paste0("sha256:",strrep("0",64))
  expect_identical(code(r5_adt_call(tampered)),"exact_r5_model_required")
  tampered<-q;tampered$model$version<-"4.0.1"
  expect_identical(code(r5_adt_call(tampered)),"exact_r5_model_required")
  expect_error(build_hl7v2_r5_adt(msg,list(version="5.0.0"),q$runner,q$sha),
              class="fhirbuild_hl7v2_r5_error")
})
