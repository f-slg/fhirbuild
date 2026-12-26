# CI-only synthetic coverage audit. No real data, model downloads or full clinical validation.
library(fhirbuild)
v <- Sys.getenv("FHIRBUILD_CORE_VERSION")
directory <- Sys.getenv("FHIRBUILD_CORE_DIRECTORY")
pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
stopifnot(nzchar(v),nzchar(directory),identical(pin,"05c2a73b8d82678a2fbaabf9ca66baee63d4e351"))
model <- build_core_model(directory,v,pin,max_cached=4L)
catalog <- build_core_catalog(model)
catalog <- catalog[!catalog$abstract,,drop=FALSE]
catalog <- catalog[order(catalog$resource_type,method="radix"),]
expected <- c("1.0.2"=94L,"3.0.2"=117L,"4.0.1"=146L,"4.3.0"=141L,
              "5.0.0"=158L,"6.0.0-snapshot1"=120L)
stopifnot(nrow(catalog)==expected[[v]])
# Same exact previously verified fixture scope, not invented generic instances.
patient <- list(resourceType="Patient",id="DEMO-COVERAGE",active=TRUE,
                gender="unknown",birthDate="2000-02-29")
obs <- list(resourceType="Observation",id="DEMO-COVERAGE",status="final",
            code=list(text="Synthetic observation"),valueString="Demo")
fixtures <- list(Patient=patient,Observation=obs)
if (v=="1.0.2") fixtures$Observation$comments <- "Demo legacy"
if (v=="3.0.2") {
  fixtures$Observation$valueString <- NULL
  fixtures$Observation$valueBoolean <- TRUE
  fixtures$Observation$comment <- "Demo STU3"
}
if (v=="4.3.0") {
  fixtures$Observation$valueString <- NULL
  fixtures$Observation$valueInteger <- 3L
}
if (v=="6.0.0-snapshot1") {
  fixtures$Observation$valueString <- NULL
  fixtures$Observation$status <- "in-process"
  fixtures$Observation$organizer <- TRUE
  fixtures$Observation$statusReason <- list(text="Demo pending")
}
if (v %in% c("4.0.1","5.0.0")) {
  coding <- list(system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="AMB")
  fixtures$Patient$name <- list(list(family="Demo",given=list("Fiction")))
  fixtures$Observation$valueString <- NULL
  fixtures$Observation$subject <- list(reference="Patient/DEMO-COVERAGE")
  fixtures$Observation$component <- list(list(code=list(text="Demo component"),valueInteger=7L))
  fixtures$Encounter <- list(resourceType="Encounter",id="DEMO-COVERAGE",status="in-progress",
    subject=list(reference="Patient/DEMO-COVERAGE"),
    class=if(v=="4.0.1") coding else list(list(coding=list(coding))))
  fixtures$Immunization <- list(resourceType="Immunization",id="DEMO-COVERAGE",status="completed",
    vaccineCode=list(text="Synthetic vaccine"),patient=list(reference="Patient/DEMO-COVERAGE"),
    occurrenceDateTime="2026-12-26T10:00:00Z")
  fixtures$Organization <- list(resourceType="Organization",id="DEMO-COVERAGE",
                               active=TRUE,name="Demo Organization")
  fixtures$DiagnosticReport <- list(resourceType="DiagnosticReport",id="DEMO-COVERAGE",status="final",
    code=list(text="Synthetic report"),result=list(list(reference="Observation/DEMO-COVERAGE")))
}
# Independent R4 table construction probe. Declaration success alone is
# insufficient; attempt actual source, graph and collection serialization.
row_types <- if(v=="4.0.1") build_capabilities() else NULL
if (v=="4.0.1") stopifnot(nrow(row_types)==143L,
  setequal(row_types$resource,catalog$resource_type[catalog$category=="row_resource"]))
safe_reason <- function(res) {
  if (isTRUE(res$accepted)) "accepted"
  else tail(res$diagnostics$reason[res$diagnostics$status=="rejected"],1L)
}
row_probe <- function(type, required) {
  stage <- "mapping"
  tryCatch({
    mapping <- build_mapping(type,c(id="id"))
    stage <- "source"
    source <- build_source(data.frame(id="DEMO-COVERAGE"),mapping)
    stage <- "graph"
    graph <- build_graph(list(source=source))
    stage <- "serialization"
    b <- jsonlite::parse_json(build_bundle_json(graph,base_url="https://example.invalid/fhir"),
                              simplifyVector=FALSE)
    stopifnot(length(b$entry)==1L,identical(b$entry[[1L]]$resource$resourceType,type),
              identical(b$entry[[1L]]$resource$id,"DEMO-COVERAGE"))
    list(status=if(length(required)) "accepted_id_only_missing_model_required" else "accepted_id_only",
         reason="id_and_type_verified_not_clinically_validated")
  },error=function(e) {
    if (inherits(e,"simpleError") && stage=="serialization")
      stop("Coverage invariant failed at synthetic serialization stage")
    list(status=paste0("rejected_",stage),reason=class(e)[[1L]])
  })
}
# R4 special containers have their own explicit source-specific paths.
special_cases <- list()
if (v=="4.0.1") {
  p <- build_source(data.frame(id="DEMO-COVERAGE"),build_mapping("Patient",c(id="id")))
  graph <- build_graph(list(patient=p))
  b <- jsonlite::parse_json(build_bundle_json(graph,base_url="https://example.invalid/fhir"),
                            simplifyVector=FALSE)
  stopifnot(identical(b$resourceType,"Bundle"),identical(b$type,"collection"),length(b$entry)==1L)
  special_cases$Bundle <- "collection_preview_verified"
  raw <- charToRaw(paste0('<ClinicalDocument xmlns="urn:hl7-org:v3">',
    '<typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>',
    '<id root="2.25.0" extension="DEMO-DOC1"/>',
    '<code code="DEMO"/><title>DEMO synthetic coverage</title>',
    '<effectiveTime value="20261226"/><confidentialityCode code="N"/>',
    '<recordTarget/><author/><custodian/><component><structuredBody/></component>',
    '</ClinicalDocument>'))
  bin <- build_cda_archive(raw)$bundle$entry[[2L]]$resource
  stopifnot(identical(bin$resourceType,"Binary"),identical(jsonlite::base64_dec(bin$data),raw))
  special_cases$Binary <- "opaque_archive_verified"
  stopifnot(inherits(try(build_mapping("Parameters",c(id="id")),silent=TRUE),"try-error"))
  special_cases$Parameters <- "no_constructor_explicit_rejection"
  # Additional clinical/general row fixtures using existing exact candidate
  # mappings, distinct from the structural assembler.
  pmap <- build_mapping("Patient",c(id="id"))
  c_map <- build_mapping("Condition",c(id="id","subject.reference"="subject","code.text"="label"),
                         references=c("subject.reference"="Patient"))
  s_map <- build_mapping("Specimen",c(id="id","subject.reference"="subject","type.text"="label"),
                         constants=list(status="available"),references=c("subject.reference"="Patient"))
  med_map <- build_mapping("MedicationRequest",c(id="id","subject.reference"="subject","medicationCodeableConcept.text"="label"),
                           constants=list(status="active",intent="order"),references=c("subject.reference"="Patient"))
  flag_map <- build_mapping("Flag",c(id="id","subject.reference"="subject","code.text"="label"),
                            constants=list(status="active"),references=c("subject.reference"="Patient"))
  mk <- function(id,m) build_source(data.frame(id=id,subject="DEMO-COVERAGE",label="Synthetic"),m)
  rich <- build_graph(list(patient=p,condition=mk("DEMO-C",c_map),specimen=mk("DEMO-S",s_map),
                           medication=mk("DEMO-M",med_map),flag=mk("DEMO-F",flag_map)))
  man <- build_manifest(rich)
  stopifnot(all(man$references$resolution=="local"),nrow(man$references)==4,
            setequal(man$resources$key,c("Patient/DEMO-COVERAGE","Condition/DEMO-C",
            "Specimen/DEMO-S","MedicationRequest/DEMO-M","Flag/DEMO-F")))
}
rows <- lapply(seq_len(nrow(catalog)),function(i) {
  type <- catalog$resource_type[[i]]
  category <- catalog$category[[i]]
  d <- build_core_elements(model,type)$elements
  prefix <- paste0(type,".")
  direct <- d[startsWith(d$path,prefix)&
    !grepl(".",substring(d$path,nchar(prefix)+1L),fixed=TRUE),,drop=FALSE]
  required <- direct$path[direct$min>0L&direct$path!=paste0(type,".id")]
  probe <- build_structural(model,list(resourceType=type,id="DEMO-COVERAGE"),strict=FALSE)
  reason <- safe_reason(probe)
  structural <- if(probe$accepted) "accepted_id_only" else
    if(reason %in% c("unsupported_resource","unsupported_release_resource")) "unsupported" else "rejected_id_only"
  fixture <- if (type %in% names(fixtures)) {
    f <- build_structural(model,fixtures[[type]],strict=FALSE)
    stopifnot(isTRUE(f$accepted),identical(f$resource,fixtures[[type]]))
    bad <- fixtures[[type]]
    bad$unknownCoverageField <- "not emitted"
    neg <- build_structural(model,bad,strict=FALSE)
    stopifnot(!neg$accepted,is.null(neg$resource))
    "accepted_explicit_fixture_negative_rejected"
  } else "not_tested"
  if (v=="4.0.1"&&category=="row_resource") {
    rp <- row_probe(type,required)
    level <- row_types$level[match(type,row_types$resource)]
  } else {
    rp <- list(status="not_applicable",reason="non_R4_row_or_special")
    level <- ""
  }
  data.frame(version=v,resource_type=type,category=category,
    direct_required_count=length(required),required_paths=paste(required,collapse="|"),
    structural_id_probe=structural,structural_reason=reason,explicit_structural_fixture=fixture,
    row_level=level,row_probe=rp$status,row_reason=rp$reason,
    special_case=if(type %in% names(special_cases)) special_cases[[type]] else "not_tested",
    richer_row_fixture=if(v=="4.0.1"&&type %in% c("Condition","Specimen","MedicationRequest","Flag"))
      "linked_graph_verified" else "not_tested",
    clinical_validation="not_performed",stringsAsFactors=FALSE)
})
matrix <- do.call(rbind,rows)
stopifnot(nrow(matrix)==expected[[v]],!anyDuplicated(matrix$resource_type),
          sum(matrix$explicit_structural_fixture=="accepted_explicit_fixture_negative_rejected")==length(fixtures))
if (v=="4.0.1") stopifnot(sum(matrix$row_probe!="not_applicable")==143L)
cat("MATRIX_START\n")
utils::write.csv(matrix,stdout(),row.names=FALSE,na="")
cat("MATRIX_END\n")
cat("Coverage rows",nrow(matrix),"\n")
print(table(matrix$structural_id_probe))
print(table(matrix$row_probe))
