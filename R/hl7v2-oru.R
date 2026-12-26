# Explicit ORU^R01 synthetic contract; not a general HL7 mapping. The source
# wire and emitted Bundle JSON are authoritative: no rounded R numeric
# resource is returned. Independent canonical source reconstruction below
# is deliberately limited to this simple ASCII non-escaped source subset.
oru_error <- function(code,segment=NULL,field=NULL) {
  fail("Synthetic ORU adapter rejected; no resource emitted.",
       c("fhirbuild_hl7v2_oru_error","fhirbuild_hl7v2_error"),
       code=code,segment=segment,field=field)
}
oru_runner_error <- function(text) {
  x <- tryCatch(hl7v2_json(text),error=function(e)NULL)
  parser <- c("InvalidLimits","MessageTooLarge","InvalidFrame","MissingMsh","InvalidDelimiters",
    "InvalidSegment","TooManySegments","TooManyFields","TooManyRepetitions","TooManyComponents",
    "TooManySubcomponents","UnterminatedEscape","UnsupportedEscape","UnsupportedCharset",
    "InvalidControlCharacter","MissingMessageType","MissingVersion")
  mapping <- c("unsupported_transport","unsupported_version","unsupported_event","unsupported_segment_sequence",
    "unmapped_field","unsupported_repetition","unsupported_component","explicit_null","unsupported_escape_scope",
    "missing_required","synthetic_scope","unsupported_structure","invalid_date","invalid_set_id",
    "unsupported_identifier","unsupported_order_code","duplicate_observation_id","unsupported_result_status",
    "unsupported_value_type","unsupported_observation_code","unsupported_unit","unsupported_numeric_lexeme",
    "unsupported_text_value")
  if(!is.list(x)||!is_scalar_text(x[["error"]])) oru_error("runner_failed")
  code <- x[["error"]]
  if(code %in% parser && hl7v2_object(x,c("error","segmentIndex","field"))) {
    segment <- NULL
  } else if(code %in% mapping && hl7v2_object(x,c("error","segment","field"))) {
    segment <- x[["segment"]]
    if(!is_scalar_text(segment)||!segment%in%c("MSH","PID","OBR","OBX","message"))
      oru_error("runner_failed")
  } else oru_error("runner_failed")
  field <- x[["field"]]
  if(!is.numeric(field)||length(field)!=1L||is.na(field)||!is.finite(field)||
     field<0||field>128||field!=floor(field)) field <- NULL
  oru_error(code,segment,field)
}
.oru_omissions <- c("MSH-1..7","MSH-10..12","MSH-18","PID-1","OBR-1","OBR-4","OBX-1")
oru_expected <- function(bytes,hash) {
  reject <- function() stop("source outside exact subset",call.=FALSE)
  raw <- as.integer(bytes)
  if(!length(raw)||utils::tail(raw,1L)!=13L||any(!raw %in% c(13L,32:126))) reject()
  rows <- strsplit(rawToChar(bytes),"\r",fixed=TRUE)[[1L]]
  if(length(rows)<4L||length(rows)>19L||any(!nzchar(rows))) reject()
  cols <- lapply(rows,strsplit,split="|",fixed=TRUE)
  cols <- lapply(cols,`[[`,1L)
  types <- vapply(cols,`[[`,"",1L)
  if(!identical(types,c("MSH","PID","OBR",rep("OBX",length(rows)-3L)))) reject()
  at <- function(x,i) if(length(x)>=i+1L)x[[i+1L]] else ""
  hx <- cols[[1L]]
  h <- function(i) if(length(hx)>=i)hx[[i]] else ""
  allowed <- function(x,fields) if(any(!which(nzchar(x[-1L]))%in%fields))reject()
  if(any(!which(nzchar(hx))%in%c(1:7,9:12,18)) ||
     !identical(h(2L),"^~\\&") ||
     !all(vapply(3:6,h,"")=="DEMO")||h(9L)!="ORU^R01^ORU_R01"||
     !hl7v2_id(h(10L))||h(11L)!="T"||h(12L)!="2.5.1"||
     !h(18L)%in%c("","ASCII")) reject()
  date <- h(7L)
  d <- paste(substr(date,1L,4L),substr(date,5L,6L),substr(date,7L,8L),sep="-")
  if(!grepl("^[0-9]{8}$",date)||!isTRUE(.r5_date(d))) reject()
  p <- cols[[2L]]
  allowed(p,c(1L,3L))
  pid <- sub("\\^\\^\\^DEMO\\^MR$","",at(p,3L))
  if(at(p,1L)!="1"||!hl7v2_id(pid)||at(p,3L)!=paste0(pid,"^^^DEMO^MR")) reject()
  obr <- cols[[3L]]
  allowed(obr,c(1L,3L,4L))
  order <- sub("\\^DEMO$","",at(obr,3L))
  if(at(obr,1L)!="1"||!hl7v2_id(order)||at(obr,3L)!=paste0(order,"^DEMO")||
     at(obr,4L)!="DEMO-LAB^Demo lab panel^L") reject()
  # All string values admitted by this contract are ASCII and JSON-safe.
  q <- function(x) as.character(jsonlite::toJSON(x,auto_unbox=TRUE))
  patient <- paste0('{"resourceType":"Patient","id":',q(pid),
    ',"identifier":[{"system":"https://example.invalid/patient-id","value":',q(pid),'}]}')
  entry <- function(type,id,r) paste0('{"fullUrl":',
    q(paste0("https://example.invalid/fhir/",type,"/",id)),',"resource":',r,'}')
  entries <- entry("Patient",pid,patient)
  subs <- ids <- character()
  for(i in seq_len(length(cols)-3L)) {
    b <- cols[[i+3L]]
    allowed(b,c(1L,2L,3L,4L,5L,6L,11L))
    subid <- at(b,4L)
    if(at(b,1L)!=as.character(i)||!hl7v2_id(subid)||subid%in%subs||at(b,11L)!="F") reject()
    subs <- c(subs,subid)
    value <- at(b,5L)
    if(at(b,2L)=="NM") {
      if(at(b,3L)!="2345-7^Glucose^LN"||at(b,6L)!="mg/dL^mg/dL^UCUM"||
         !grepl("^(0|[1-9][0-9]*)([.][0-9]+)?$",value)||
         nchar(gsub(".","",value,fixed=TRUE))>18L) reject()
      code <- "2345-7"; display <- "Glucose"; system <- "http://loinc.org"
      payload <- paste0('"valueQuantity":{"value":',value,
        ',"unit":"mg/dL","system":"http://unitsofmeasure.org","code":"mg/dL"}')
    } else if(at(b,2L)=="ST") {
      if(at(b,3L)!="DEMO-COMMENT^Demo comment^L"||nzchar(at(b,6L))||
         !grepl("^Demo[A-Za-z0-9 ._-]*$",value)||nchar(value,type="bytes")>256L) reject()
      code <- "DEMO-COMMENT"; display <- "Demo comment"; system <- "https://example.invalid/lab-code"
      payload <- paste0('"valueString":',q(value))
    } else reject()
    key <- paste(order,code,subid,sep="|")
    id <- paste0("DEMO-",substr(digest::digest(key,algo="sha256",serialize=FALSE),1L,59L))
    if(id%in%ids) reject()
    ids <- c(ids,id)
    observation <- paste0('{"resourceType":"Observation","id":',q(id),
      ',"identifier":[{"system":"https://example.invalid/observation-id","value":',q(key),
      '}],"status":"final","code":{"coding":[{"system":',q(system),
      ',"code":',q(code),',"display":',q(display),'}]},"subject":{"reference":',
      q(paste0("Patient/",pid)),'},',payload,'}')
    entries <- c(entries,entry("Observation",id,observation))
  }
  bundle <- paste0('{"resourceType":"Bundle","type":"collection","entry":[',paste(entries,collapse=","),']}')
  wire <- paste0('{"input_sha256":',q(hash),',"target":"4.0.1","mapping":"synthetic-oru-r4-v1",',
    '"transportMetadataNotMapped":[',paste(vapply(.oru_omissions,q,""),collapse=","),'],',
    '"orderContext":{"fillerId":',q(order),',"serviceCode":"DEMO-LAB"},"bundle":',bundle,'}\n')
  list(wire=wire,bundle=bundle,expected_keys=c(paste0("Patient/",pid),paste0("Observation/",ids)),
       order=order)
}

#' Build a bounded synthetic v2.5.1 ORU R01 laboratory R4 collection preview.
build_hl7v2_oru <- function(message, runner, runner_sha256, target="4.0.1") {
  if(!identical(target,"4.0.1")) oru_error("unsupported_target")
  if(missing(runner_sha256)||!is_scalar_text(runner_sha256)||
     !grepl("^[0-9a-f]{64}$",runner_sha256)) oru_error("runner_pin_required")
  if(is_scalar_text(message)) {
    if(nchar(message,type="bytes")>65536L) oru_error("input_limit")
    bytes <- charToRaw(enc2utf8(message))
  } else if(is.raw(message)&&is.null(attributes(message))) bytes <- message
  else oru_error("invalid_input")
  if(!length(bytes)||length(bytes)>65536L) oru_error("input_limit")
  if(!is_scalar_text(runner)||!file.exists(runner)||dir.exists(runner)||file.access(runner,1L)!=0L)
    oru_error("runner_unavailable")
  if(!requireNamespace("digest",quietly=TRUE)) oru_error("optional_dependency_unavailable")
  windows <- identical(.Platform$OS.type,"windows")
  if(windows) hl7v2_windows_require(runner,runner_sha256)
  else if(.Platform$OS.type!="unix"||!file.exists("/bin/sh")) oru_error("runner_platform_unsupported")
  exe <- tryCatch(normalizePath(runner,mustWork=TRUE),error=function(e)oru_error("runner_unavailable"))
  folder <- tempfile("fhirbuild-oru-")
  if(!dir.create(folder,mode="0700")) oru_error("local_io")
  on.exit(unlink(folder,recursive=TRUE),add=TRUE)
  size <- file.info(exe)$size
  if(is.na(size)||size<=0L||size>64*1024^2) oru_error("runner_size")
  binary <- file.path(folder,if(windows)"runner.exe" else "runner")
  if(!file.copy(exe,binary,overwrite=FALSE)||(!windows&&!Sys.chmod(binary,"0700")))
    oru_error("runner_unavailable")
  actual <- digest::digest(binary,file=TRUE,algo="sha256")
  if(!identical(actual,runner_sha256)) oru_error("runner_hash_mismatch")
  if(windows) hl7v2_windows_pe(binary)
  hash <- digest::digest(bytes,algo="sha256",serialize=FALSE)
  input <- file.path(folder,"input"); output <- file.path(folder,"output"); errors <- file.path(folder,"error")
  status <- tryCatch({
    writeBin(bytes,input)
    if(!windows&&!Sys.chmod(input,"0600")) oru_error("local_io")
    if(windows) hl7v2_windows_run(binary,"--oru-r4-v1",input,output,errors,10L,4194304L,"runner_output_limit")
    else suppressWarnings(system2("/bin/sh",
      args=c("-c",shQuote('ulimit -f 8192 || exit 125; exec "$1" --oru-r4-v1'),
             "fhirbuild-runner",shQuote(binary)),stdin=input,stdout=output,stderr=errors,timeout=10L))
  },error=function(e){
    if(inherits(e,"fhirbuild_hl7v2_error")) stop(e)
    oru_error("runner_failed")
  })
  if(!identical(as.integer(status),0L)) {
    if(identical(as.integer(status),124L)) oru_error("runner_timeout")
    if(identical(as.integer(status),125L)) oru_error("runner_limit_unavailable")
    oru_runner_error(hl7v2_read(errors,8192L))
  }
  if(file.info(errors)$size!=0L) oru_error("runner_contract_failure")
  wire <- hl7v2_read(output,4194304L)
  expected <- tryCatch(oru_expected(bytes,hash),error=function(e)NULL)
  if(is.null(expected)||!identical(charToRaw(wire),charToRaw(expected$wire)))
    oru_error("runner_source_contract_failure")
  # Parse only transiently for structural/graph identity checks. Numeric
  # values in the R object may round: return literal wire, not this object.
  bundle <- hl7v2_json(expected$bundle)
  checked <- tryCatch(inspect_graph(lapply(bundle$entry,`[[`,"resource"),"closed"),
                      error=function(e)NULL)
  if(is.null(checked)||!identical(checked$keys,expected$expected_keys)||
     nrow(checked$references)!=length(expected$expected_keys)-1L||
     !all(checked$references$resolution=="local")) oru_error("runner_contract_failure")
  list(target="4.0.1",mapping="synthetic-oru-r4-v1",input_sha256=hash,
       runner_sha256=actual,source_bytes=bytes,json=wire,bundle_json=expected$bundle,
       transport_metadata_not_mapped=.oru_omissions,
       order_context=list(fillerId=expected$order,serviceCode="DEMO-LAB"),
       reference_resolution="local_graph_checked",
       scope="synthetic negotiated lab subset; exact decimal wire; no clinical validation")
}
