# Exact new public-R4 terminology candidate gate regression only.
library(fhirbuild);library(fhircore)
pin<-Sys.getenv("QA_CORE_PIN")
stopifnot(pin%in%c("429a67d2ad7d8d9bf42ba85bcd0937fdb763a607","445b4055b0412a659acb28b5ea611d4a5f8111d2"),
          identical(packageDescription("fhircore")$RemoteSha,pin),
          identical(as.character(packageVersion("fhircore")),"0.1.0.9000"))
f4<-"sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245"
f5<-"sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"
for (item in list(c("4.0.1",Sys.getenv("QA_R4_PATH"),f4),c("5.0.0",Sys.getenv("QA_R5_PATH"),f5))) {
  m<-build_core_model(item[2],item[1],candidate_sha=pin,expected_manifest=item[3])
  p<-list(resourceType="Patient",id="DEMO-P",active=TRUE,gender="female")
  ok<-build_release_inspect(m,p,preview=TRUE,datatypes=TRUE)
  stopifnot(identical(m$candidate_sha,pin),identical(m$manifest_fingerprint,item[3]),
    ok$status=="supported_subset",identical(ok$resource,p))
  b<-p;b$unknownField<-TRUE
  bad<-build_release_inspect(m,b,preview=TRUE,datatypes=TRUE)
  stopifnot(is.null(bad$resource))
  for(wrong in c("af19c2e66c9910ada47d05b273dc464cea5b518f",strrep("0",40),
                  if(pin=="429a67d2ad7d8d9bf42ba85bcd0937fdb763a607") "445b4055b0412a659acb28b5ea611d4a5f8111d2" else "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607")) {
    stopifnot(inherits(tryCatch(build_core_observed(item[1],wrong),error=identity),"fhirbuild_model_error"))
  }
  stopifnot(inherits(tryCatch(build_core_observed(item[1],NULL),error=identity),"fhirbuild_model_error"),
            inherits(tryCatch(build_core_model(item[2],item[1],candidate_sha=pin,expected_manifest=paste0("sha256:",strrep("0",64))),error=identity),"fhirbuild_model_error"))
}
if(pin=="429a67d2ad7d8d9bf42ba85bcd0937fdb763a607") {
  term<-core_terminology_r4_spec(Sys.getenv("QA_R4_ARCHIVE"),c("administrative-gender","encounter-status"),
        c("administrative-gender","encounter-status"),
        c("http://hl7.org/fhir/administrative-gender"="4.0.1","http://hl7.org/fhir/encounter-status"="4.0.1"))
  a<-core_terminology_member(term$handle,"http://hl7.org/fhir/ValueSet/administrative-gender","4.0.1",
       "http://hl7.org/fhir/administrative-gender","4.0.1","female")
  b<-core_terminology_member(term$handle,"http://hl7.org/fhir/ValueSet/encounter-status","4.0.1",
       "http://hl7.org/fhir/encounter-status","4.0.1","finished")
  stopifnot(isTRUE(a$membership),isTRUE(b$membership),nrow(term$artifacts)==4L)
}
cat("EXACT_CORE_GATE_PASS",pin,"R4/R5 model+Patient strict positive/negatives; exact installed pin; release default intact\n")
