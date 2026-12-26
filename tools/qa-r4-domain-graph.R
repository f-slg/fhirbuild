# Separate CI-only audit. Exact upstream QA fixture input, no copying or logs of values.
library(fhirbuild)
library(fhirviews)
qa <- Sys.getenv("FHIRVIEWS_QA_SOURCE")
stopifnot(nzchar(qa), as.character(packageVersion("fhirviews"))=="0.6.0.9000")
e <- new.env(parent=globalenv())
# Execute the published independent QA first, pin its source and reuse its
# exact mappings, constants, data and gap specs, not re-created approximations.
wd <- getwd()
setwd(qa)
invisible(capture.output(sys.source("data-raw/qa-r4-coverage.R",envir=e)))
setwd(wd)
stopifnot(length(e$fixtures)==139L,length(e$gap)==8L,length(e$expected)==143L)

write_ndjson <- function(rs) {
  file <- tempfile(fileext=".ndjson")
  on.exit(unlink(file),add=TRUE)
  fhir_write(rs,file)
  readLines(file,encoding="UTF-8")
}
canonical <- function(x) {
  if (!is.list(x)) return(x)
  if (!is.null(names(x))) x <- x[order(names(x),method="radix")]
  lapply(x,canonical)
}
probe <- function(type,kind,index,fields,constants,rows,expected_json=NULL) {
  stage <- "upstream"
  m <- fhir_mapping(type,fields=fields,constants=constants)
  upstream <- fhir_from_table(rows,m)
  line <- write_ndjson(upstream)
  stopifnot(length(line)==1L)
  if (!is.null(expected_json)) stopifnot(identical(line,expected_json))
  make_row <- function(status,reason="",paths="",missing=NA_integer_,external=NA_integer_,
                       contained=NA_integer_,history_missing=NA_integer_,history_local=NA_integer_,closed=FALSE) {
    data.frame(resource_type=type,fixture_kind=kind,fixture_index=index,
      status=status,reason=reason,reference_paths=paths,missing_refs=missing,
      external_refs=external,contained_refs=contained,history_missing_refs=history_missing,
      history_local_refs=history_local,closed_graph=closed,
      clinical_validation="not_performed",stringsAsFactors=FALSE)
  }
  tryCatch({
    stage <- "mapping"
    bm <- build_mapping(type,fields=fields,constants=as.list(constants))
    stage <- "source"
    src <- build_source(rows,bm)
    stage <- "graph"
    graph <- build_graph(list(fixture=src),reference_policy="allow_external")
    stage <- "resource_comparison"
    actual <- write_ndjson(build_resources(graph))
    # Keep source decimal representations in NDJSON. Canonical parse equality
    # alone would not detect decimal source lexical precision changes.
    stopifnot(identical(actual,line))
    stage <- "bundle_comparison"
    blob <- build_bundle_json(graph,base_url="https://example.invalid/fhir")
    b <- jsonlite::parse_json(blob,simplifyVector=FALSE)
    stopifnot(length(b$entry)==1L,identical(canonical(b$entry[[1L]]$resource),
      canonical(jsonlite::parse_json(line,simplifyVector=FALSE))))
    stage <- "ledger"
    ref <- build_manifest(graph)$references
    stopifnot(all(ref$resolution %in% c("local","contained","containing","missing","external","history_missing","history_local")))
    missing <- sum(ref$resolution=="missing")
    external <- sum(ref$resolution=="external")
    make_row("accepted_full_fixture","exact_ndjson_and_bundle_semantic_comparison",
      "",missing,external,sum(ref$resolution %in% c("contained","containing")),
      sum(ref$resolution=="history_missing"),sum(ref$resolution=="history_local"),
      missing+external+sum(ref$resolution=="history_missing")==0)
  },error=function(err) {
    # Data mismatch or serialization regression must fail the job, not silently
    # downgrade to unsupported. Rejected graph/mapping inputs remain auditable.
    if (stage %in% c("resource_comparison","bundle_comparison","ledger"))
      stop("Unexpected comparison/serialization invariant: ",type," / ",stage,call.=FALSE)
    paths <- if (is.data.frame(err$references)) {
      paste(unique(paste(err$references$path,err$references$resolution,sep=":")),collapse="|")
    } else if (is.character(err$campo)) paste(err$campo,collapse="|")
    else if (is.character(err$path)) paste(err$path,collapse="|") else ""
    make_row(paste0("rejected_",stage),class(err)[[1L]],paths)
  })
}
case_rows <- lapply(seq_along(e$fixtures),function(i) {
  x <- jsonlite::parse_json(e$fixtures[[i]],simplifyVector=FALSE)
  targets <- unlist(x$destinos)
  contained_type <- grepl("^contained\\[[0-9]+\\]\\.resourceType$",targets)
  columns <- paste0("c",seq_along(targets))
  rows <- as.data.frame(stats::setNames(x$valores,columns))
  probe(x$recurso,"normalized_upstream",i,
    stats::setNames(columns[!contained_type],targets[!contained_type]),
    stats::setNames(x$valores[contained_type],targets[contained_type]),rows,x$json)
})
gaps <- lapply(seq_along(e$gap),function(i) {
  type <- names(e$gap)[i]
  probe(type,"synthetic_gap",i,c(id="id"),e$gap[[i]]$constants,
        data.frame(id="qa-example"))
})
cases <- do.call(rbind,c(case_rows,gaps))
stopifnot(nrow(cases)==147L,setequal(cases$resource_type,e$expected))
summary <- do.call(rbind,lapply(sort(e$expected,method="radix"),function(t) {
  x <- cases[cases$resource_type==t,]
  ok <- x$status=="accepted_full_fixture"
  data.frame(resource_type=t,fixture_count=nrow(x),accepted=sum(ok),rejected=sum(!ok),
    accepted_closed=sum(ok & x$closed_graph),
    accepted_with_missing_or_external=sum(ok & !x$closed_graph),
    rejected_status=paste(unique(x$status[!ok]),collapse="|"),
    rejection_reason=paste(unique(x$reason[!ok]),collapse="|"),
    rejected_paths=paste(unique(x$reference_paths[!ok]),collapse="|"),
    clinical_validation="not_performed",stringsAsFactors=FALSE)
}))
stopifnot(nrow(summary)==143L,sum(summary$fixture_count)==147L,
          sum(summary$accepted)+sum(summary$rejected)==147L,
          all(summary$accepted>=1L),sum(cases$history_missing_refs,na.rm=TRUE)>=2L)

# Independent special paths, each with explicit scope.
p <- build_source(data.frame(id="DEMO-SPECIAL"),build_mapping("Patient",c(id="id")))
b <- jsonlite::parse_json(build_bundle_json(build_graph(list(patient=p)),
  base_url="https://example.invalid/fhir"),simplifyVector=FALSE)
stopifnot(identical(b$resourceType,"Bundle"),identical(b$type,"collection"),length(b$entry)==1L)
raw <- charToRaw(paste0('<ClinicalDocument xmlns="urn:hl7-org:v3">',
 '<typeId root="2.16.840.1.113883.1.3" extension="POCD_HD000040"/>',
 '<id root="2.25.0" extension="DEMO-DOC1"/><code code="DEMO"/>',
 '<title>DEMO synthetic coverage</title><effectiveTime value="20261226"/>',
 '<confidentialityCode code="N"/><recordTarget/><author/><custodian/>',
 '<component><structuredBody/></component></ClinicalDocument>'))
bin <- build_cda_archive(raw)$bundle$entry[[2L]]$resource
stopifnot(identical(bin$resourceType,"Binary"),identical(jsonlite::base64_dec(bin$data),raw),
 inherits(try(build_mapping("Parameters",c(id="id")),silent=TRUE),"try-error"))
cat("SPECIAL Bundle collection PASS; Binary opaque bytes PASS; Parameters no constructor rejection PASS\n")
cat("CASES_START\n"); utils::write.csv(cases,stdout(),row.names=FALSE,na=""); cat("CASES_END\n")
cat("MATRIX_START\n"); utils::write.csv(summary,stdout(),row.names=FALSE,na=""); cat("MATRIX_END\n")
cat("accepted fixtures:",sum(cases$status=="accepted_full_fixture"),"/147; resource types with positive full fixture:",sum(summary$accepted>0),"/143\n")
cat("positive resource types with at least one closed graph:",sum(summary$accepted_closed>0),"/143\n")
cat("Not clinical/profile/terminology/server validation; external/missing references recorded, not resolved.\n")
