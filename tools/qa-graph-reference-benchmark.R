args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==3L,args[1] %in% c("baseline","optimized"))
variant <- args[1]
.libPaths(c(args[2],.libPaths()))
library(fhirbuild)
stopifnot(identical(normalizePath(find.package("fhirbuild")),normalizePath(file.path(args[2],"fhirbuild"))))
clock <- function() unname(proc.time()[["elapsed"]])
hwm <- function() as.numeric(sub("^VmHWM:[[:space:]]*([0-9]+)[[:space:]]+kB.*$", "\\1",grep("^VmHWM:",readLines("/proc/self/status"),value=TRUE)))
measure <- function(start,phase) cat("STAGE",phase,"seconds",clock()-start,"process_cumulative_peak_rss_kib",hwm(),"\n")
check <- function(v,msg) if (!isTRUE(v)) stop(msg,call.=FALSE)
types <- c("Patient","Encounter","Observation","Immunization","DiagnosticReport")
refs <- c("Encounter/subject.reference","Observation/subject.reference","Observation/encounter.reference",
          "Immunization/patient.reference","Immunization/encounter.reference","DiagnosticReport/subject.reference",
          "DiagnosticReport/encounter.reference","DiagnosticReport/result[0].reference")
make_ids <- function(i) {
  x <- sprintf("%09d",i)
  data.frame(p=paste0("synthetic-p-",x),e=paste0("synthetic-e-",x),o=paste0("synthetic-o-",x),
    im=paste0("synthetic-i-",x),d=paste0("synthetic-d-",x),stringsAsFactors=FALSE)
}
# Exact supported row mapping paths, no real clinical terminology or inferential semantics.
M <- function(type,fields,constants=list(),references=character()) fhirbuild::build_mapping(type,fields,constants,references)
maps <- list(
 patient=M("Patient",c(id="p"),list(active=TRUE)),
 encounter=M("Encounter",c(id="e","subject.reference"="p"),
   list(status="finished","class.system"="http://terminology.hl7.org/CodeSystem/v3-ActCode","class.code"="AMB"),
   c("subject.reference"="Patient")),
 obs=M("Observation",c(id="o","subject.reference"="p","encounter.reference"="e"),
   list(status="final","code.text"="Synthetic result","valueInteger"=7L),
   c("subject.reference"="Patient","encounter.reference"="Encounter")),
 imm=M("Immunization",c(id="im","patient.reference"="p","encounter.reference"="e"),
   list(status="completed","vaccineCode.text"="Synthetic vaccine","occurrenceDateTime"="2026-01-01"),
   c("patient.reference"="Patient","encounter.reference"="Encounter")),
 dr=M("DiagnosticReport",c(id="d","subject.reference"="p","encounter.reference"="e","result[0].reference"="o"),
   list(status="final","code.text"="Synthetic report"),
   c("subject.reference"="Patient","encounter.reference"="Encounter","result[0].reference"="Observation")))
build_chunk <- function(dat) {
  source <- lapply(maps,function(m) fhirbuild::build_source(dat,m))
  graph <- fhirbuild::build_graph(source)
  g <- fhirbuild::build_manifest(graph)
  expected_keys <- c(paste0("Patient/",dat$p),paste0("Encounter/",dat$e),paste0("Observation/",dat$o),
                     paste0("Immunization/",dat$im),paste0("DiagnosticReport/",dat$d))
  expected_links <- c(paste0("Encounter/",dat$e,"|Patient/",dat$p),
    paste0("Observation/",dat$o,"|Patient/",dat$p),paste0("Observation/",dat$o,"|Encounter/",dat$e),
    paste0("Immunization/",dat$im,"|Patient/",dat$p),paste0("Immunization/",dat$im,"|Encounter/",dat$e),
    paste0("DiagnosticReport/",dat$d,"|Patient/",dat$p),paste0("DiagnosticReport/",dat$d,"|Encounter/",dat$e),
    paste0("DiagnosticReport/",dat$d,"|Observation/",dat$o))
  check(nrow(g$resources)==nrow(dat)*5L && !anyDuplicated(g$resources$key) &&
          setequal(g$resources$key,expected_keys),"Graph keys disagree")
  check(nrow(g$references)==nrow(dat)*8L && all(g$references$resolution=="local") &&
          identical(g$references$target,g$references$resolved_key) &&
          setequal(paste(g$references$source,g$references$target,sep="|"),expected_links),"Graph reference targets disagree")
  graph
}

# Exact mixed graph from the previously observed 100k benchmark, chunk=200 patient
# families (1000 resources). Only 1k and 5k; no ETL/SQLite/time extrapolation.
run <- function(N) {
  p <- tempfile("qa-graph-")
  stopifnot(dir.create(p,mode="0700"))
  on.exit(unlink(p,recursive=TRUE),add=TRUE)
  hashes <- character(); manifests <- character(); btime <- wtime <- 0
  count <- refs_count <- 0L; bytes <- 0
  for (j in seq_len(N/1000L)) {
    dat <- make_ids(seq.int((j-1L)*200L+1L,j*200L))
    t <- clock(); g <- build_chunk(dat); btime <- btime+clock()-t
    f <- file.path(p,paste0(j,".ndjson"))
    t <- clock(); build_write(g,f); wtime <- wtime+clock()-t
    m <- build_manifest(g)
    hashes <- c(hashes,digest::digest(f,algo="sha256",file=TRUE))
    manifests <- c(manifests,digest::digest(m,algo="sha256",serializeVersion=3L))
    count <- count+nrow(m$resources); refs_count <- refs_count+nrow(m$references)
    bytes <- bytes+file.info(f)$size
    rm(g,m); invisible(gc())
  }
  stopifnot(count==N,refs_count==N/5L*8L)
  out <- list(variant=variant,N=N,resources=count,references=refs_count,ndjson_bytes=bytes,
    ndjson_digest=digest::digest(paste(hashes,collapse="\n"),algo="sha256",serialize=FALSE),
    manifest_digest=digest::digest(paste(manifests,collapse="\n"),algo="sha256",serialize=FALSE),
    build_seconds=btime,write_seconds=wtime,peak_rss_kib=hwm())
  cat("BENCHMARK",jsonlite::toJSON(out,auto_unbox=TRUE,digits=NA),"\n")
  out
}
# Independent decimal parity and literal refusal. Check exact public wire + graph
# hashes in each fresh process, not a normalized JSON comparison.
p <- build_source(data.frame(id="DEMO-P"),build_mapping("Patient",fields=c(id="id")))
o <- build_source(data.frame(id="DEMO-O",p="DEMO-P",q="9007199254740993.01"),
  build_mapping("Observation",fields=c(id="id","subject.reference"="p","valueQuantity.value"="q"),
  constants=list(status="final","code.text"="Toy"),
  references=c("subject.reference"="Patient")))
g <- build_graph(list(p=p,o=o))
tmp <- tempfile()
build_write(g,tmp)
wire <- readLines(tmp,warn=FALSE)
stopifnot(any(grepl("9007199254740993.01",wire,fixed=TRUE)))
decimal <- digest::digest(tmp,algo="sha256",file=TRUE)
unlink(tmp)
bad <- tryCatch(build_graph(list(o=o)),error=identity)
stopifnot(inherits(bad,"fhirbuild_reference_error"))
duplicate <- tryCatch(build_graph(list(p=p,dup=p)),error=identity)
stopifnot(inherits(duplicate,"fhirbuild_identity_error"))
a <- getFromNamespace("inspect_graph","fhirbuild")
# Preserve contained path ordering, exclude a canonical URI and retained
# literal reference; supported exact graph checks only.
fixture <- list(list(resourceType="Patient",id="DEMO-P"),
                list(resourceType="Observation",id="DEMO-O",subject=list(reference="Patient/DEMO-P"),
                     contained=list(list(resourceType="Patient",id="DEMO-C")),
                     performer=list(list(reference="#DEMO-C"))))
f <- a(fixture,"closed")
stopifnot(identical(f$references$resolution,c("local","contained")))
controls <- list(decimal_sha256=decimal,contained_manifest_sha256=digest::digest(f,algo="sha256",serializeVersion=3L),
                 dangling_error=class(bad)[1L],duplicate_error=class(duplicate)[1L])
result <- list(controls=controls,benchmarks=lapply(c(1000L,5000L),run))
jsonlite::write_json(result,args[3],auto_unbox=TRUE,digits=NA)
