# QA only: installed exact fhirbuild package; internal native experiment is not exported.
library(fhirbuild)
args <- commandArgs(trailingOnly=TRUE)
stopifnot(length(args)==2L,args[1]%in%c("internal","single","batch"))
lane <- args[1]; output <- args[2]
runner <- Sys.getenv("QA_ER7_RUNNER")
runner_pin <- Sys.getenv("QA_ER7_RUNNER_SHA")
dllpath <- Sys.getenv("QA_ER7_DLL")
dll_pin <- Sys.getenv("QA_ER7_DLL_SHA")
stopifnot(file.exists(runner),file.exists(dllpath),
  identical(digest::digest(runner,file=TRUE,algo="sha256"),runner_pin),
  identical(digest::digest(dllpath,file=TRUE,algo="sha256"),dll_pin))
if(lane=="internal"){
  dll <- dyn.load(dllpath)
  sym <- getNativeSymbolInfo("qa_er7_call",PACKAGE=dll)$address
}
ib <- function(name)getFromNamespace(name,"fhirbuild")
sha <- function(x)digest::digest(x,algo="sha256",serialize=FALSE)
adt_bytes <- ib(".adt_batch_bytes")
oru_bytes <- function(message) {
  if(is.character(message)&&length(message)==1L&&!is.na(message)&&nzchar(message)){
    if(nchar(message,type="bytes")>65536L)ib("oru_error")("input_limit")
    bytes<-charToRaw(enc2utf8(message))
  }else if(is.raw(message)&&is.null(attributes(message)))bytes<-message
  else ib("oru_error")("invalid_input")
  if(!length(bytes)||length(bytes)>65536L)ib("oru_error")("input_limit")
  bytes
}
# Shared with existing R API: identical postconditions; no new clinical logic.
ado <- function(bytes,wire,hash){
  p <- ib("hl7v2_json")(wire)
  ib("hl7v2_validate")(p,ib("hl7v2_adapter")("4.0.1"),hash)
  ib("hl7v2_source_check")(bytes,p)
  p$json <- wire
  p
}
oro <- function(bytes,wire,hash){
  expected <- tryCatch(ib("oru_expected")(bytes,hash),error=function(e)NULL)
  if(is.null(expected)||!identical(charToRaw(wire),charToRaw(expected$wire)))
    ib("oru_error")("runner_source_contract_failure")
  bundle <- ib("hl7v2_json")(expected$bundle)
  checked <- tryCatch(ib("inspect_graph")(lapply(bundle$entry, function(x)x$resource),"closed"),
                      error=function(e)NULL)
  if(is.null(checked)||!identical(checked$keys,expected$expected_keys)||
      nrow(checked$references)!=length(expected$expected_keys)-1L||
      !all(checked$references$resolution=="local"))ib("oru_error")("runner_contract_failure")
  list(target="4.0.1",mapping="synthetic-oru-r4-v1",input_sha256=hash,
       source_bytes=bytes,json=wire,bundle_json=expected$bundle,
       transport_metadata_not_mapped=ib(".oru_omissions"),
       order_context=list(fillerId=expected$order,serviceCode="DEMO-LAB"),
       reference_resolution="local_graph_checked",
       scope="synthetic negotiated lab subset; exact decimal wire; no clinical validation")
}
internal <- function(message,oru=FALSE){
  bytes<-if(oru)oru_bytes(message)else adt_bytes(message)
  hash<-sha(bytes)
  x<-.Call(sym,bytes,if(oru)1L else 0L)
  stopifnot(is.list(x),length(x)==2L,identical(typeof(x[[1L]]),"integer"),
            x[[1L]]%in%c(0L,1L),is.raw(x[[2L]]),length(x[[2L]])>0L,
            length(x[[2L]])<=4194304L)
  raw<-x[[2L]]
  if(any(raw==as.raw(0L))||tail(raw,1L)!=as.raw(10L)||
     any(head(raw,-1L)%in%as.raw(c(10L,13L))))ib("hl7v2_error")("runner_contract_failure")
  wire<-rawToChar(raw)
  if(!validUTF8(wire))ib("hl7v2_error")("runner_contract_failure")
  if(x[[1L]]==1L){
    if(length(raw)>8192L)ib("hl7v2_error")("runner_contract_failure")
    if(oru)ib("oru_runner_error")(wire)else ib("hl7v2_runner_error")(wire)
  }
  if(oru)oro(bytes,wire,hash)else ado(bytes,wire,hash)
}
normalize <- function(x){
  if(inherits(x,"fhirbuild_hl7v2_error"))return(list(accepted=FALSE,code=x$code,
     segment=if(is.null(x$segment))NA_character_ else x$segment,
     field=if(is.null(x$field))NA_integer_ else as.integer(x$field)))
  # Only distinct transport-library provenance differs between execution paths.
  x$runner_sha256<-NULL
  list(accepted=TRUE,record=x)
}
one <- function(m,oru=FALSE){
  x<-tryCatch(if(lane=="internal")internal(m,oru)else if(oru)
      build_hl7v2_oru(m,runner,runner_pin)else
      build_hl7v2(m,runner,runner_sha256=runner_pin),
      fhirbuild_hl7v2_error=identity)
  normalize(x)
}
batch_fixture <- function(i,event=if(i%%2L) "A01" else "A04") {
  paste0(paste(c(
    paste0("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^",event,
           "^ADT_A01|DEMO-M",i,"|T|2.5.1"),
    paste0("EVN|",event,"|20261226"),
    paste0("PID|1||DEMO-P",i,"^^^DEMO^MR||Demo\\F\\Family^DemoGiven||20000229|F"),
    paste0("PV1|",paste(c("1",if(event=="A01") "I" else "O",rep("",16),
       paste0("DEMO-V",i,"^^^DEMO^VN")),collapse="|"))
  ),collapse="\r"),"\r")
}
batch_workload <- function(n) {
  lapply(seq_len(n),function(i) {
    x <- batch_fixture(i)
    if (i%%4L!=0L) return(x)
    switch(as.character((i%/%4L)%%3L),
      "0"=sub("20000229","19000229",x,fixed=TRUE),
      "1"=sub("ADT^A04","ADT^A03",x,fixed=TRUE),
      "2"=c(charToRaw(x),as.raw(0L)))
  })
}
oru_fixture <- function(value="12.50") {
  obx <- function(i,type,code,sub,value,unit="",status="F")
    paste0("OBX|",paste(c(i,type,code,sub,value,unit,"","","","",status),collapse="|"))
  paste0(paste(c("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ORU^R01^ORU_R01|DEMO-M|T|2.5.1",
    "PID|1||DEMO-P^^^DEMO^MR","OBR|1||DEMO-ORDER^DEMO|DEMO-LAB^Demo lab panel^L",
    obx("1","NM","2345-7^Glucose^LN","DEMO-O1",value,"mg/dL^mg/dL^UCUM"),
    obx("2","ST","DEMO-COMMENT^Demo comment^L","DEMO-O2","Demo text result")),collapse="\r"),"\r")
}

msgs<-batch_workload(100L)
oru_msgs<-list(oru_fixture("12.50"),oru_fixture("9007199254740993.01"),oru_fixture("0"),
  sub("2345-7","99999-9",oru_fixture(),fixed=TRUE),
  sub("|F\r","|P\r",oru_fixture(),fixed=TRUE),
  c(charToRaw(oru_fixture()),as.raw(0L)),
  sub("DEMO-O2","DEMO-O1",oru_fixture(),fixed=TRUE))
hwm<-function()as.numeric(sub("^VmHWM:[[:space:]]*([0-9]+)[[:space:]]+kB.*$","\\1",
                            grep("^VmHWM:",readLines("/proc/self/status"),value=TRUE)))
# One warmup per lane outside measured work; batch is invocation distinct.
if(lane=="internal"||lane=="single")invisible(one(batch_fixture(123L)))
else invisible(build_hl7v2_batch(list(batch_fixture(123L)),runner,runner_pin))
invisible(gc())
t0<-proc.time()
if(lane=="batch"){
  result<-build_hl7v2_batch(msgs,runner,runner_pin)
  adt<-lapply(seq_along(msgs),function(i){
    if(result$ledger$status[i]=="accepted")normalize(result$records[[i]])
    else list(accepted=FALSE,code=result$ledger$error_code[i],
              segment=result$ledger$segment[i],field=result$ledger$field[i])
  })
}else adt<-lapply(msgs,one)
tim<-proc.time()-t0
cat("MEASURE",lane,"ADT100",unname(tim[["elapsed"]]),unname(tim[["user.self"]]),
    unname(tim[["sys.self"]]),hwm(),sep="\t");cat("\n")
stopifnot(sum(vapply(adt,function(x)x$accepted,logical(1)))==75L)
oru<-NULL
if(lane!="batch"){
  t0<-proc.time();oru<-lapply(oru_msgs,one,oru=TRUE);tim<-proc.time()-t0
  cat("MEASURE",lane,"ORU7",unname(tim[["elapsed"]]),unname(tim[["user.self"]]),
      unname(tim[["sys.self"]]),hwm(),sep="\t");cat("\n")
  stopifnot(sum(vapply(oru,function(x)x$accepted,logical(1)))==3L)
}
# Additional negatives compare exactly between internal and individual API.
neg<-NULL
if(lane!="batch"){
  x<-batch_fixture(42L)
  tests<-list(list(msg=raw(),oru=FALSE),list(msg=raw(1048577L),oru=FALSE),
    list(msg=c(charToRaw(x),as.raw(0L)),oru=FALSE),
    list(msg=as.raw(c(255,254,13)),oru=FALSE),
    list(msg=charToRaw(substr(x,1L,60L)),oru=FALSE),
    list(msg=raw(65537L),oru=TRUE),list(msg=raw(),oru=TRUE),
    list(msg=as.raw(c(255,254,13)),oru=TRUE),
    list(msg=charToRaw(substr(oru_fixture(),1L,60L)),oru=TRUE))
  neg<-lapply(tests,function(x)one(x$msg,x$oru))
  stopifnot(all(!vapply(neg,function(x)x$accepted,logical(1))))
}
if(lane=="internal"){
  bad<-list(list(raw(),0L),list(raw(1048577L),0L),list(raw(65537L),1L),
    list("not raw",0L),list(as.raw(13),NA_integer_),list(as.raw(13),2L),
    list(structure(as.raw(13),tag="x"),0L))
  for(q in bad)stopifnot(inherits(tryCatch(.Call(sym,q[[1]],q[[2]]),error=identity),"error"))
  a<-internal(batch_fixture(1L)); b<-adt_bytes(batch_fixture(2L))
  # Relabel old input hash cannot pass independent source fields.
  stale<-sub(a$input_sha256,sha(b),a$json,fixed=TRUE)
  stopifnot(inherits(tryCatch(ado(b,stale,sha(b)),error=identity),"fhirbuild_hl7v2_error"))
  o<-internal(oru_fixture("12.50"),TRUE)
  stopifnot(inherits(tryCatch(oro(oru_bytes(oru_fixture("12.50")),
       sub("12.50","12.51",o$json,fixed=TRUE),o$input_sha256),error=identity),"fhirbuild_hl7v2_error"))
  # Small GC-stress call ensures R-owned payload remains rooted.
  raw_fixture<-adt_bytes(batch_fixture(1L))
  gctorture(TRUE)
  tryCatch(stopifnot(identical(.Call(sym,raw_fixture,0L),list(0L,charToRaw(a$json)))),finally=gctorture(FALSE))
}
saveRDS(list(adt=adt,oru=oru,negative=neg),output,version=3)
cat("CONTROLS",lane,"synthetic ADT 75/25; ORU and malformed guards where applicable\n")
