library(fhirbuild)
library(jsonlite)
args<-commandArgs(trailingOnly=TRUE);stopifnot(length(args)==3L)
sha<-function(raw)digest::digest(raw,algo="sha256",serialize=FALSE)
readraw<-function(path,cap) {
  n<-file.info(path)$size
  stopifnot(!is.na(n),n>0,n<=cap)
  raw<-readBin(path,"raw",n=as.integer(n)+1L);stopifnot(length(raw)==n);raw
}
cases<-c("BaseMissingIdentifier","ProfilePositive","ProfileMissingIdentifier")
results<-list();manifests<-list();bs<-list();os<-list()
for(n in cases){
  b<-readraw(file.path(args[1],paste0(n,".json")),4L*1024L*1024L)
  o<-readraw(file.path(args[2],paste0(n,".outcome.json")),1024L*1024L)
  config<-readraw(file.path(args[3],paste0(n,".configuration.json")),16384L)
  c<-parse_json(rawToChar(config),simplifyVector=FALSE)
  stopifnot(identical(c$case,n),identical(c$input_sha256,sha(b)),identical(c$outcome_sha256,sha(o)),
    identical(c$profile$version,"1.0.0"),identical(c$profile$sha256,
      "7bdde73f51be17727f843f4472481bd9e8de034d73004c5c0b721b3de7021183"))
  # This manifest is constructed by the trusted local QA producer after actual
  # execution and byte verification. API itself still does not verify execution.
  m<-charToRaw(as.character(toJSON(list(contract="offline-r4-outcome-v1",
    fixture_kind="official-offline-artifact",fhir_version="4.0.1",
    model_manifest_sha256="610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245",
    input_sha256=sha(b),outcome_sha256=sha(o),validator=list(engine="HL7 Validator",
       version="7.0.11",artifact_sha256="db028266d7aab261abd72b586aa24e9846600e67f5337439d04a1e2d312ba4ec",
       configuration_sha256=sha(config))),auto_unbox=TRUE)))
  x<-build_outcome_report(b,o,m,sha(m))
  stopifnot(x$closed_literal_graph,identical(x$original_outcome_bytes,o),
    identical(x$input_sha256,sha(b)),identical(x$outcome_sha256,sha(o)),
    identical(x$provenance$validator$configuration_sha256,sha(config)),
    identical(x$evidence_status,"caller_pinned_official_artifact_claim"),
    !x$execution_verified,!x$clinical_validation,!x$remote_writes)
  results[[n]]<-x;manifests[[n]]<-m;bs[[n]]<-b;os[[n]]<-o
  cat("R_INTAKE",n,"state",x$state,"severity",paste(names(x$counts),x$counts,collapse=";"),
      "manifest",x$manifest_sha256,"config",sha(config),"\n")
}
errors<-function(x)sum(x$counts[c("fatal","error")])
stopifnot(errors(results$BaseMissingIdentifier)==0L,errors(results$ProfilePositive)==0L,
          errors(results$ProfileMissingIdentifier)>0L,
          identical(results$ProfileMissingIdentifier$state,"quarantine"))
stale<-function(b,o,m){
  e<-tryCatch(build_outcome_report(b,o,m,sha(m)),error=identity)
  stopifnot(inherits(e,"fhirbuild_outcome_error"))
  e$code
}
stopifnot(identical(stale(bs$ProfileMissingIdentifier,os$ProfilePositive,manifests$ProfilePositive),"input_hash_mismatch"),
          identical(stale(bs$ProfilePositive,os$ProfileMissingIdentifier,manifests$ProfilePositive),"outcome_hash_mismatch"))
badpin<-tryCatch(build_outcome_report(bs$ProfilePositive,os$ProfilePositive,manifests$ProfilePositive,
             strrep("0",64)),error=identity)
stopifnot(inherits(badpin,"fhirbuild_outcome_error"),identical(badpin$code,"manifest_hash_mismatch"))
cat("R_PROFILE_INTAKE_PASS all original issues and exact byte/config pins; stale input, wrong outcome and manifest mismatch refused\n")
