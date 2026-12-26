# CI-only, exact installed candidate pair; no network in R.
library(fhirbuild)
library(fhircore)
pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
stopifnot(identical(pin,"af19c2e66c9910ada47d05b273dc464cea5b518f"),
 identical(as.character(packageVersion("fhircore")),"0.1.0"),
 identical(as.character(packageVersion("fhirbuild")),"0.3.0.9000"),
 identical(as.character(packageVersion("fhirviews")),"0.6.0.9000"),
 nrow(fhirviews::fhir_mapping_resources())==143L)
d4 <- Sys.getenv("QA_R4_DIR")
d5 <- Sys.getenv("QA_R5_DIR")
h4 <- "sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245"
h5 <- "sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"
r4 <- build_core_model(d4,"4.0.1",pin,expected_manifest=h4)
r5 <- build_core_model(d5,"5.0.0",pin,expected_manifest=h5)
stopifnot(r4$provider_mode=="candidate",r4$provider_version=="0.1.0",
 identical(r4$candidate_sha,pin),identical(r4$manifest_fingerprint,h4),
 identical(r5$manifest_fingerprint,h5),
 sum(!build_core_catalog(r4)$abstract)==146L,sum(!build_core_catalog(r5)$abstract)==158L)
p <- list(resourceType="Patient",id="DEMO-P",name=list(list(family="Demo",given=list("Synthetic"))))
for (m in list(r4,r5)) {
  got <- build_release_inspect(m,p,preview=TRUE,datatypes=TRUE)
  stopifnot(identical(got$status,"supported_subset"),identical(got$resource,p),
    "HumanName" %in% names(got$datatype_fingerprints),
    identical(got$version,m$version))
  bad <- p; bad$notAField <- TRUE
  got <- build_release_inspect(m,bad,preview=TRUE,datatypes=TRUE)
  stopifnot(identical(got$status,"rejected"),is.null(got$resource))
}
stopifnot(identical(build_r5_inspect(r5,p,datatypes=TRUE,preview=TRUE)$resource,p))
obs <- '{"resourceType":"Observation","id":"DEMO-O","status":"final","code":{"text":"Synthetic"},"valueQuantity":{"value":9007199254740993.01,"system":"https://example.invalid/units","code":"demo"}}'
wire <- build_semantic_r4_r5(obs,r4,r5,"4.0.1","5.0.0","lab")
stopifnot(wire$accepted,identical(wire$resource_json,obs),identical(wire$source_wire_fingerprint,wire$target_wire_fingerprint))
refuse <- function(x) inherits(tryCatch(force(x),error=identity),"fhirbuild_model_error")
stopifnot(refuse(build_core_model(d4,"4.0.1","970ca940f6e3b1ba58de8722de98bbb8967b83da")),
 refuse(build_core_model(d4,"4.0.1",strrep("0",40))),
 refuse(build_core_model(d4,"4.0.1",pin,expected_manifest=h5)))
# Regular release-provider mode stays available but does not silently permit
# multi-release candidate-only structural inspection.
base <- build_core_model(d4,"4.0.1",expected_manifest=h4)
stopifnot(identical(base$provider_mode,"release"),refuse(build_release_inspect(base,p)))
param <- build_parameters(r4,list(list(name="demo",valueString="Synthetic")))
stopifnot(identical(param$resource$resourceType,"Parameters"))
patient <- build_source(data.frame(id="DEMO-P"),build_mapping("Patient",c(id="id")))
graph <- build_graph(list(patient=patient))
bundle <- jsonlite::parse_json(build_bundle_json(graph,base_url="https://example.invalid/fhir"),simplifyVector=FALSE)
stopifnot(identical(bundle$entry[[1]]$resource$id,"DEMO-P"))
cat("Exact af19 release metadata candidate + final views: R4/R5 model pins, nested datatype preview, unknown rejection, semantic exact wire, Parameters and graph PASS; old dev/wrong SHA/mismatched manifest and release-mode inspector refusal PASS\n")
