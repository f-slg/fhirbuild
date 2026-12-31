test_that("release adapter uses exact installed supported core without RemoteSha", {
  skip_if_not_installed("fhircore",minimum_version="0.1.0")
  d4 <- Sys.getenv("FHIRBUILD_RELEASE_R4_DIRECTORY")
  d5 <- Sys.getenv("FHIRBUILD_RELEASE_R5_DIRECTORY")
  skip_if(!nzchar(d4)||!nzchar(d5),"pinned local release model fixtures not supplied")
  expect_identical(as.character(packageVersion("fhircore")),"0.1.0")
  expect_null(packageDescription("fhircore")$RemoteSha)
  h4 <- "sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245"
  h5 <- "sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"
  m4 <- build_core_model(d4,"4.0.1",NULL,expected_manifest=h4)
  m5 <- build_core_model(d5,"5.0.0",NULL,expected_manifest=h5)
  expect_identical(m4$provider_mode,"release")
  expect_identical(m5$provider_version,"0.1.0")
  expect_identical(m4$manifest_fingerprint,h4)
  expect_identical(m5$manifest_fingerprint,h5)
  expect_identical(sum(!build_core_catalog(m4)$abstract),146L)
  expect_identical(sum(!build_core_catalog(m5)$abstract),158L)
  expect_true(nrow(build_core_observed("4.0.1"))>146L)
  a <- build_core_elements(m4,"Encounter")$elements
  b <- build_core_elements(m5,"Encounter")$elements
  expect_identical(a$type_codes[[which(a$path=="Encounter.class")]],"Coding")
  expect_identical(b$type_codes[[which(b$path=="Encounter.class")]],"CodeableConcept")
  p <- list(resourceType="Patient",id="DEMO-RELEASE",active=TRUE,gender="unknown")
  expect_true(build_structural(m4,p)$accepted)
  expect_true(build_structural(m5,p)$accepted)
  e4 <- list(resourceType="Encounter",id="DEMO-E",status="in-progress",
              class=list(system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="AMB"))
  e5 <- e4
  e5$class <- list(list(coding=list(e4$class)))
  expect_true(build_structural(m4,e4)$accepted)
  expect_true(build_structural(m5,e5)$accepted)
  expect_false(build_structural(m4,e5,strict=FALSE)$accepted)
  expect_false(build_structural(m5,e4,strict=FALSE)$accepted)
  expect_error(build_core_model(d4,"4.0.1",NULL,expected_manifest=h5),class="fhirbuild_model_error")
  expect_error(build_core_model(d4,"4.0.1","05c2a73b8d82678a2fbaabf9ca66baee63d4e351"),
               class="fhirbuild_model_error")
  expect_error(build_core_model(d4,"0.0.82"),class="fhirbuild_model_error")
  m4$manifest_fingerprint <- h5
  expect_error(build_core_elements(m4,"Patient"),class="fhirbuild_model_error")
})
