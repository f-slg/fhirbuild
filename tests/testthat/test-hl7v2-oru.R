oru_fixture <- function(value="12.50") {
  obx <- function(i,type,code,sub,value,unit="",status="F")
    paste0("OBX|",paste(c(i,type,code,sub,value,unit,"","","","",status),collapse="|"))
  paste0(paste(c("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ORU^R01^ORU_R01|DEMO-M|T|2.5.1",
    "PID|1||DEMO-P^^^DEMO^MR","OBR|1||DEMO-ORDER^DEMO|DEMO-LAB^Demo lab panel^L",
    obx("1","NM","2345-7^Glucose^LN","DEMO-O1",value,"mg/dL^mg/dL^UCUM"),
    obx("2","ST","DEMO-COMMENT^Demo comment^L","DEMO-O2","Demo text result")),collapse="\r"),"\r")
}
oru_native <- function() {
  path <- Sys.getenv("FHIRBUILD_NATIVE_RUNNER")
  skip_if(!nzchar(path),"Native runner not explicitly provided")
  skip_if_not_installed("digest")
  list(path=path,sha=digest::digest(path,file=TRUE,algo="sha256"))
}
oru_test_code <- function(x) tryCatch(force(x),fhirbuild_hl7v2_error=function(e)e$code)
test_that("ORU source bytes, local references and decimal JSON tokens remain exact", {
  native <- oru_native()
  for(value in c("12.50","9007199254740993.01","0")) {
    msg <- oru_fixture(value)
    got <- build_hl7v2_oru(msg,native$path,native$sha)
    expect_identical(got,build_hl7v2_oru(charToRaw(msg),native$path,native$sha))
    expect_identical(got$source_bytes,charToRaw(msg))
    expect_identical(got$input_sha256,digest::digest(charToRaw(msg),algo="sha256",serialize=FALSE))
    expect_identical(got$runner_sha256,native$sha)
    expect_identical(got$mapping,"synthetic-oru-r4-v1")
    expect_identical(fhirbuild:::semantic_number_tokens(got$bundle_json),value)
    expect_false("bundle"%in%names(got)) # No rounded R numeric resource emitted.
    expect_true(jsonlite::validate(got$bundle_json))
    rs <- jsonlite::parse_json(got$bundle_json,simplifyVector=FALSE)$entry
    expect_length(rs,3L)
    expect_identical(rs[[1L]]$resource$id,"DEMO-P")
    expect_identical(rs[[2L]]$resource$subject$reference,"Patient/DEMO-P")
    expect_identical(rs[[2L]]$resource$valueQuantity$code,"mg/dL")
    expect_identical(rs[[3L]]$resource$valueString,"Demo text result")
    expect_identical(got$order_context$fillerId,"DEMO-ORDER")
    expect_true("OBR-4"%in%got$transport_metadata_not_mapped)
    key <- "DEMO-ORDER|2345-7|DEMO-O1"
    expect_identical(rs[[2L]]$resource$id,paste0("DEMO-",substr(digest::digest(key,algo="sha256",serialize=FALSE),1L,59L)))
    expect_identical(rs[[2L]]$resource$identifier[[1L]]$value,key)
    expect_false(identical(rs[[2L]]$resource$id,rs[[3L]]$resource$id))
  }
})
test_that("ORU explicit unsupported fields, statuses, identities, lexemes and transport reject", {
  native <- oru_native()
  msg <- oru_fixture()
  bad <- list(
    c("ORU_R01","ORU_R30","unsupported_structure"),
    c("2.5.1","2.7","unsupported_version"),c("|T|","|P|","synthetic_scope"),
    c("DEMO-O2","DEMO-O1","duplicate_observation_id"),
    c("2345-7","99999-9","unsupported_observation_code"),c("mg/dL^mg/dL^UCUM","mmol/L^mmol/L^UCUM","unsupported_unit"),
    c("mg/dL^mg/dL^UCUM","","unsupported_unit"),c("|F\r","|P\r","unsupported_result_status"),
    c("|F\r","|\r","unsupported_result_status"),
    c("|NM|","|SN|","unsupported_value_type"),c("12.50","012.50","unsupported_numeric_lexeme"),
    c("12.50","1e9","unsupported_numeric_lexeme"),c("12.50","12~13","unsupported_repetition"),
    c("12.50","-1.2","unsupported_numeric_lexeme"),c("12.50","1234567890123456789","unsupported_numeric_lexeme"),
    c("Demo text result","Demo\\F\\text","unsupported_escape_scope"),
    c("Demo text result","Patient data","unsupported_text_value"),c("Demo lab panel","Wrong panel","unsupported_order_code"),
    c("PID|1||","PID|1|DEMO-P|","unmapped_field"),c("OBX|2|","OBX|3|","invalid_set_id"))
  for(f in bad) {
    e <- tryCatch(build_hl7v2_oru(sub(f[[1]],f[[2]],msg,fixed=TRUE),native$path,native$sha),
                  fhirbuild_hl7v2_error=identity)
    expect_s3_class(e,"fhirbuild_hl7v2_error")
    expect_identical(e$code,f[[3]],info=paste(f[[1]],f[[2]]))
    expect_false(grepl("DEMO-P|Demo text result",conditionMessage(e)))
  }
  expect_identical(oru_test_code(build_hl7v2_oru(paste0(msg,"NTE|1||Demo note\r"),native$path,native$sha)),
                   "unsupported_segment_sequence")
  expect_identical(oru_test_code(build_hl7v2_oru(sub("\r","\r\n",msg,fixed=TRUE),native$path,native$sha)),
                   "unsupported_transport")
  expect_identical(oru_test_code(build_hl7v2_oru(msg,native$path)),"runner_pin_required")
  expect_identical(oru_test_code(build_hl7v2_oru(msg,native$path,strrep("0",64))),"runner_hash_mismatch")
  expect_identical(oru_test_code(build_hl7v2_oru(msg,native$path,native$sha,"6.0.0-snapshot1")),"unsupported_target")
  expect_identical(oru_test_code(build_hl7v2_oru(raw(65537L),native$path,native$sha)),"input_limit")
})
test_that("Independent exact ORU wire contract rejects stale or altered decimal even with approved test pin", {
  native <- oru_native()
  msg <- oru_fixture("9007199254740993.01")
  a <- build_hl7v2_oru(msg,native$path,native$sha)
  changed <- oru_fixture("12.50")
  changed_hash <- digest::digest(charToRaw(changed),algo="sha256",serialize=FALSE)
  relabel <- sub(a$input_sha256,changed_hash,a$json,fixed=TRUE)
  altered <- sub("9007199254740993.01","9007199254740993.00",a$json,fixed=TRUE)
  run <- function(payload,input=msg) {
    if(.Platform$OS.type=="windows") {
      windows_faulty_runner(payload,fn=function(exe,sha)
        oru_test_code(build_hl7v2_oru(input,exe,sha)))
    } else {
      fake <- tempfile()
      on.exit(unlink(fake))
      writeLines(c("#!/bin/sh","cat <<'END_ORU'",trimws(payload),"END_ORU"),fake)
      Sys.chmod(fake,"0700")
      oru_test_code(build_hl7v2_oru(input,fake,digest::digest(fake,file=TRUE,algo="sha256")))
    }
  }
  expect_identical(run(a$json,changed),"runner_source_contract_failure")
  expect_identical(run(relabel,changed),"runner_source_contract_failure")
  expect_identical(run(altered),"runner_source_contract_failure")
})
test_that("ORU integer lexical subset also passes exact official R4 base resource inspector", {
  native <- oru_native()
  directory <- Sys.getenv("FHIRBUILD_ORU_R4_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!nzchar(directory)||!nzchar(pin),"Explicit local official R4 model fixture required")
  m <- build_core_model(directory,"4.0.1",pin,
    expected_manifest="sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245")
  got <- build_hl7v2_oru(oru_fixture("12"),native$path,native$sha)
  entries <- jsonlite::parse_json(got$bundle_json,simplifyVector=FALSE)$entry
  for(entry in entries) {
    res <- build_release_inspect(m,entry$resource,preview=TRUE,datatypes=TRUE,
                                 advanced=TRUE,integer_decimal=TRUE)
    expect_identical(res$status,"supported_subset")
    expect_identical(res$resource,entry$resource)
  }
})
