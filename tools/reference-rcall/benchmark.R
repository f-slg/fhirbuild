# QA-only: three implementations have the same R character-vector contract
# and return identical canonical raw output, no CLI launch inside timing.
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==3L,args[1] %in% c("R","C17","Rust"))
variant <- args[1]; dllpath <- args[2]; output_dir <- args[3]
dll <- dyn.load(dllpath)
c_sym <- getNativeSymbolInfo("qa_resolve_c",PACKAGE=dll)$address
r_sym <- getNativeSymbolInfo("qa_resolve_r",PACKAGE=dll)$address
states <- c("unique","duplicate_key","invalid_key","resolved","missing_source",
            "duplicate_source","invalid_source","missing_target","duplicate_target",
            "invalid_target","external")
key_ok <- function(x) grepl("\\A(Patient|Encounter|Observation|Immunization|DiagnosticReport)/[A-Za-z0-9.-]{1,64}\\z",x,perl=TRUE,useBytes=TRUE)
ext_ok <- function(x) grepl("\\Ahttps://example[.]invalid/external/[A-Za-z0-9.-]{1,64}\\z",x,perl=TRUE,useBytes=TRUE)
r_kernel <- function(keys,s,t) {
  plain <- function(x)is.character(x)&&is.null(attributes(x))
  if(!all(vapply(list(keys,s,t),plain,logical(1)))||!length(keys)||
      length(keys)>200000L||length(s)>400000L||length(s)!=length(t))
    stop("invalid_normalized_input")
  bytes <- 0
  for(x in list(keys,s,t)){
    if(anyNA(x)||any(!grepl("\\A[ -~]*\\z",x,perl=TRUE,useBytes=TRUE)))
      stop("invalid_normalized_input")
    n <- nchar(x,type="bytes")
    if(any(n>384L)) stop("invalid_normalized_input")
    bytes <- bytes+sum(n)
    if(bytes>64*1024^2)stop("invalid_normalized_input")
  }
  valid <- key_ok(keys); allk <- keys[valid]
  duplicates <- allk[duplicated(allk)|duplicated(allk,fromLast=TRUE)]
  ks <- ifelse(!valid,3L,ifelse(keys%in%duplicates,2L,1L))
  rs <- rep(4L,length(s))
  rs[!t%in%allk]<-8L;rs[t%in%duplicates]<-9L
  rs[!key_ok(t)]<-10L;rs[ext_ok(t)]<-11L
  rs[!s%in%allk]<-5L;rs[s%in%duplicates]<-6L;rs[!key_ok(s)]<-7L
  c(ks,rs)
}
resolve <- switch(variant,R=r_kernel,
  C17=function(k,s,t).Call(c_sym,k,s,t),
  Rust=function(k,s,t).Call(r_sym,k,s,t))
# Shared R wire formation included in every timed call, identical return bytes.
entry <- function(k,s,t) {
  status <- resolve(k,s,t)
  stopifnot(is.integer(status),length(status)==length(k)+length(s),
            all(status %in% seq_along(states)))
  n<-length(k);m<-length(s)
  lines<-c(paste("K",seq_len(n),states[status[seq_len(n)]],sep="\t"),
    if(m)paste("R",seq_len(m),states[status[n+seq_len(m)]],sep="\t")else character())
  charToRaw(paste0(paste(lines,collapse="\n"),"\n"))
}
make <- function(N) {
  n <- N/5L;i <- seq_len(n)
  p <- sprintf("Patient/synthetic-p-%09d",i)
  e <- sprintf("Encounter/synthetic-e-%09d",i)
  o <- sprintf("Observation/synthetic-o-%09d",i)
  im <- sprintf("Immunization/synthetic-i-%09d",i)
  d <- sprintf("DiagnosticReport/synthetic-d-%09d",i)
  list(k=c(p,e,o,im,d),s=c(e,o,o,im,im,d,d,d),t=c(p,p,e,p,e,p,e,o))
}
control <- function() {
  k<-c("Patient/DEMO-P","Observation/DEMO-O","Patient/DEMO-D","Patient/DEMO-D",
       "Patient/with space","Unknown/DEMO-X","Patient/DEMO-Q","Patient/")
  s<-c(rep("Observation/DEMO-O",3),"Patient/DEMO-D","Patient/DEMO-ABSENT","Unknown/DEMO-X",
       rep("Observation/DEMO-O",4),"","Patient/DEMO-Q",paste0("Patient/",strrep("x",65)))
  t<-c("Patient/DEMO-P","Patient/DEMO-NO","Patient/DEMO-D","Patient/DEMO-P","Patient/DEMO-P",
       "Patient/DEMO-P","https://example.invalid/external/DEMO-EX","http://example.invalid/external/DEMO-EX",
       "Patient/with space","","Patient/DEMO-P","Patient/DEMO-Q","Patient/DEMO-P")
  want<-c(1L,1L,2L,2L,3L,3L,1L,3L,4L,8L,9L,6L,5L,7L,11L,10L,10L,10L,7L,4L,7L)
  stopifnot(identical(resolve(k,s,t),want),identical(resolve("Patient/DEMO-P",character(),character()),1L))
  writeBin(entry(k,s,t),file.path(output_dir,"adversarial.tsv"))
  bad <- list(list(NULL,s,t),list(NA_character_,character(),character()),
    list(k,c(s,NA_character_),c(t,"x")),list(k,s,c(t,NA_character_)),list(character(),s,t),
    list(k,s,t[-1L]),list(setNames(k,seq_along(k)),s,t),list(as.list(k),s,t),
    list("Patient/é",character(),character()),list("Patient/\n",character(),character()),
    list(strrep("X",385),character(),character()),list(rep("Patient/X",200001L),character(),character()),
    list(k,rep("Patient/X",400001L),rep("Patient/X",400001L)))
  for(x in bad){
    a <- tryCatch(do.call(resolve,x),error=identity)
    stopifnot(inherits(a,"error"),identical(conditionMessage(a),"invalid_normalized_input"))
  }
  # Small deferred string/GC-sensitive case with direct registered native entry.
  # Never call R API from Rust; C roots each materialized ALTREP CHARSXP.
  deferred <- as.character(1:10)
  stopifnot(identical(resolve(deferred,character(),character()),rep(3L,10)))
  if(variant!="R"){
    gctorture(TRUE)
    tryCatch(stopifnot(identical(resolve(k,s,t),want)),finally=gctorture(FALSE))
  }
  cat("CONTROLS",variant,"21 statuses and 13 refused argument shapes plus zero-reference and ALTREP\n")
}
control()
# Warm only tiny positive call; all workload generation outside timed call.
invisible(entry("Patient/DEMO-P",character(),character()))
hwm <- function()as.numeric(sub("^VmHWM:[[:space:]]*([0-9]+)[[:space:]]+kB.*$","\\1",
                                grep("^VmHWM:",readLines("/proc/self/status"),value=TRUE)))
for(N in c(10000L,100000L)){
  x<-make(N);invisible(gc())
  t0<-proc.time();out<-entry(x$k,x$s,x$t);tim<-proc.time()-t0
  rss<-hwm()
  # Verification outside timed call; canonical raw output already materialized.
  stopifnot(length(x$k)==N,length(x$s)==N/5L*8L)
  writeBin(out,file.path(output_dir,paste0(N,".tsv")))
  cat("MEASURE",variant,N,length(x$s),length(out),unname(tim[["elapsed"]]),
      unname(tim[["user.self"]]),unname(tim[["sys.self"]]),rss,sep="\t");cat("\n")
  rm(x,out);invisible(gc())
}
