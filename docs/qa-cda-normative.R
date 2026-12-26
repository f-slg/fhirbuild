library(fhirbuild)
library(xml2)
library(digest)
library(jsonlite)
stopifnot(Sys.getenv("CDA_QA_SCHEMA") != "", file.exists(Sys.getenv("CDA_QA_SCHEMA")))
schema <- read_xml(Sys.getenv("CDA_QA_SCHEMA"), options="NONET")
fixture <- function(attest=FALSE) {
  paste0('<?xml version="1.0" encoding="UTF-8"?>\r\n',
    '<ClinicalDocument xmlns="urn:hl7-org:v3">\r\n',
    '<typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>',
    '<id root="2.25.0" extension="DEMO-ARCHIVE-1"/>',
    '<code nullFlavor="UNK"/><title>DEMO archive schema fixture</title>',
    '<effectiveTime value="20261226"/><confidentialityCode code="N" codeSystem="2.16.840.1.113883.5.25"/>',
    '<recordTarget><patientRole><id root="2.25.0" extension="DEMO-PATIENT"/></patientRole></recordTarget>',
    '<author><time value="20261226"/><assignedAuthor><id root="2.25.0" extension="DEMO-AUTHOR"/></assignedAuthor></author>',
    '<custodian><assignedCustodian><representedCustodianOrganization><id root="2.25.0" extension="DEMO-ORG"/></representedCustodianOrganization></assignedCustodian></custodian>',
    if (attest) '<legalAuthenticator><time value="20261226"/><signatureCode code="S"/><assignedEntity><id root="2.25.0" extension="DEMO-AUTHOR"/></assignedEntity></legalAuthenticator>' else '',
    '<component><structuredBody><component><section><title>DEMO section</title><text><paragraph>DEMO synthetic &amp; exact bytes.</paragraph></text></section></component></structuredBody></component>\r\n',
    '</ClinicalDocument>\r\n')
}
validate <- function(s) {
  z <- xml_validate(read_xml(charToRaw(s), options="NONET"), schema)
  list(valid=isTRUE(z), errors=length(attr(z,"errors")))
}
archive <- function(s,attest=FALSE) {
  raw <- charToRaw(s); a <- build_cda_archive(raw)
  d <- a$bundle$entry[[1]]$resource; b <- a$bundle$entry[[2]]$resource
  stopifnot(identical(a, build_cda_archive(raw)),
    identical(a$source_sha256,digest(raw,algo="sha256",serialize=FALSE)),
    identical(a$source_bytes,length(raw)), identical(a$bundle$type,"collection"),
    identical(d$resourceType,"DocumentReference"), identical(b$resourceType,"Binary"),
    identical(d$id,a$source_sha256),identical(b$id,a$source_sha256),
    identical(d$masterIdentifier,list(system="urn:oid:2.25.0",value="DEMO-ARCHIVE-1")),
    identical(base64_dec(b$data),raw),
    identical(d$content[[1]]$attachment$url,paste0("Binary/",b$id)),
    identical(d$content[[1]]$attachment$size,length(raw)),
    identical(d$content[[1]]$attachment$hash,base64_enc(digest(raw,algo="sha1",serialize=FALSE,raw=TRUE))),
    identical(a$signature$legal_authenticator_present,attest),
    !a$signature$verified,!a$signature$transferred,!a$signature$markup_present,
    is.null(d$subject),is.null(d$author),is.null(d$type),is.null(d$context))
  cat("ARCHIVE",length(raw),a$source_sha256,"attestation_present",attest,"signature_verified",a$signature$verified,"\n")
  return(a)
}
for(attest in c(FALSE,TRUE)) {
  s<-fixture(attest); q<-validate(s)
  cat("SCHEMA_POSITIVE",attest,q$valid,q$errors,"\n")
  stopifnot(q$valid)
  archive(s,attest)
}
s<-fixture()
bad <- list(empty_recordTarget=sub('<recordTarget>.*?</recordTarget>','<recordTarget/>',s),
  missing_body_section=sub('<structuredBody>.*?</structuredBody>','<structuredBody/>',s),
  invalid_fixed_class=sub('<ClinicalDocument xmlns="urn:hl7-org:v3">','<ClinicalDocument classCode="WRONG" xmlns="urn:hl7-org:v3">',s,fixed=TRUE),
  missing_author_time=sub('<time value="20261226"/>','',s,fixed=TRUE))
for(n in names(bad)) {
  q<-validate(bad[[n]])
  cat("SCHEMA_NEGATIVE",n,q$valid,q$errors,"\n")
  stopifnot(!q$valid)
  # Original API is intentionally opaque; schema-invalid input may be admitted.
  z<-tryCatch(build_cda_archive(charToRaw(bad[[n]])),fhirbuild_cda_error=identity)
  cat("OPAQUE_API_NEGATIVE",n,if(inherits(z,"fhirbuild_cda_error")) z$code else "archived_without_schema_validation","\n")
}
reject<-function(x,code,target="4.0.1"){
  z<-tryCatch(build_cda_archive(charToRaw(x),target=target),fhirbuild_cda_error=identity)
  stopifnot(inherits(z,"fhirbuild_cda_error"),identical(z$code,code),!grepl("SECRET",conditionMessage(z)))
  cat("API_GUARD",code,"\n")
}
reject(sub('<ClinicalDocument','<!DOCTYPE ClinicalDocument SYSTEM "https://example.invalid/SECRET"><ClinicalDocument',s,fixed=TRUE),"markup_declaration_forbidden")
reject(paste0('<?xml-stylesheet href="https://example.invalid/SECRET"?>',s),"processing_instruction_forbidden")
reject(sub('urn:hl7-org:v3','urn:wrong',s,fixed=TRUE),"unsupported_root")
reject(sub('DEMO-ARCHIVE-1','REAL-ID',s,fixed=TRUE),"synthetic_scope")
reject(s,"unsupported_target","5.0.0")
cat("CDA_SCHEMA_ARCHIVE_QA_COMPLETE\n")
