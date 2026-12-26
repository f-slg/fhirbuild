library(fhirbuild)
library(fhircore)
library(testthat)
pin <- "445b4055b0412a659acb28b5ea611d4a5f8111d2"
stopifnot(as.character(packageVersion("fhircore"))=="0.1.0.9000",
          as.character(packageVersion("fhirviews"))=="0.6.0.9000")
test_that("phase2 explicit core candidate identity, models and released gate remain separate", {
  p <- list(resourceType="Patient",id="DEMO-P",active=TRUE,
    birthDate="2000-02-29",name=list(list(family="Synthetic",given=list("Demo"))))
  models <- list("4.0.1"=build_core_model(Sys.getenv("QA_R4_PATH"),"4.0.1",pin,
    expected_manifest="sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245"),
    "5.0.0"=build_core_model(Sys.getenv("QA_R5_PATH"),"5.0.0",pin,
      expected_manifest="sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"))
  for(v in names(models)) {
    m <- models[[v]]
    expect_identical(m$provider_version,"0.1.0.9000")
    expect_identical(m$candidate_sha,pin)
    a <- build_release_inspect(m,p,datatypes=TRUE,preview=TRUE)
    expect_identical(a$status,"supported_subset")
    expect_identical(a$resource,p)
    expect_identical(a$version,v)
    expect_true("HumanName"%in%names(a$datatype_fingerprints))
    bad <- p;bad$unknownElement <- "not accepted"
    x <- build_release_inspect(m,bad,datatypes=TRUE,preview=TRUE)
    expect_false(x$structural_checks_complete)
    expect_null(x$resource)
    obs <- list(resourceType="Observation",id="DEMO-O",status="final",
                code=list(text="Synthetic"),subject=list(reference="Patient/DEMO-P"),
                valueString="Synthetic")
    expect_identical(build_release_inspect(m,obs,datatypes=TRUE,preview=TRUE)$resource,obs)
    expect_error(build_core_observed(v,NULL),class="fhirbuild_model_error")
    expect_error(build_core_observed(v,"af19c2e66c9910ada47d05b273dc464cea5b518f"),
                 class="fhirbuild_model_error")
    expect_error(build_core_observed(v,"970ca940f6e3b1ba58de8722de98bbb8967b83da"),
                 class="fhirbuild_model_error")
    expect_error(build_core_observed(v,strrep("a",40)),class="fhirbuild_model_error")
  }
  expect_error(build_core_model(Sys.getenv("QA_R4_PATH"),"4.0.1",pin,
                 expected_manifest=paste0("sha256:",strrep("a",64))),class="fhirbuild_model_error")
})
oru_fixture <- function(value="12.50") {
  obx <- function(i,type,code,sub,value,unit="",status="F")
    paste0("OBX|",paste(c(i,type,code,sub,value,unit,"","","","",status),collapse="|"))
  paste0(paste(c("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ORU^R01^ORU_R01|DEMO-M|T|2.5.1",
    "PID|1||DEMO-P^^^DEMO^MR","OBR|1||DEMO-ORDER^DEMO|DEMO-LAB^Demo lab panel^L",
    obx("1","NM","2345-7^Glucose^LN","DEMO-O1",value,"mg/dL^mg/dL^UCUM"),
    obx("2","ST","DEMO-COMMENT^Demo comment^L","DEMO-O2","Demo text result")),collapse="\r"),"\r")
}
fixture_hl7v2 <- function(event = "A01", class = "I") {
  paste0(paste(c(
    paste0("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^",
           event, "^ADT_A01|DEMO-MSG|T|2.5.1"),
    paste0("EVN|", event, "|20261226"),
    "PID|1||DEMO-P^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F",
    paste0("PV1|", paste(c("1", class, rep("", 16), "DEMO-V^^^DEMO^VN"), collapse = "|"))
  ), collapse = "\r"), "\r")
}


test_that("tiny native ORU and ADT source/wire sanity on exact runner", {
  runner <- Sys.getenv("QA_NATIVE_RUNNER")
  stopifnot(file.exists(runner))
  sh <- digest::digest(runner,file=TRUE,algo="sha256")
  msg <- oru_fixture("9007199254740993.01")
  o <- build_hl7v2_oru(msg,runner,sh)
  expect_identical(fhirbuild:::semantic_number_tokens(o$bundle_json),"9007199254740993.01")
  expect_identical(o$source_bytes,charToRaw(msg))
  expect_true(jsonlite::validate(o$bundle_json))
  expect_error(build_hl7v2_oru(sub("2345-7","99999-9",msg,fixed=TRUE),runner,sh),
               class="fhirbuild_hl7v2_error")
  a <- build_hl7v2(fixture_hl7v2(),runner,runner_sha256=sh)
  expect_identical(a$bundle$entry[[2]]$resource$subject$reference,"Patient/DEMO-P")
  expect_identical(a$bundle$entry[[1]]$resource$name[[1]]$family,"Demo|Family")
  expect_identical(a$runner_sha256,sh)
  expect_error(build_hl7v2(fixture_hl7v2(),runner,runner_sha256=strrep("0",64)),
               class="fhirbuild_hl7v2_error")
})
