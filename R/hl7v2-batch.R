# A separate opt-in synthetic ADT batch contract. The plain single-message
# adapter and its own validation remain unchanged.
.adt_batch_magic <- charToRaw("FBADT-BATCH-V1\n")
.adt_result_magic <- charToRaw("FBADT-RESULT-V1\n")
.adt_batch_max_count <- 1000L
.adt_batch_max_message <- 1048576L
.adt_batch_max_input <- 16 * 1024^2
.adt_batch_max_frame_output <- 4 * 1024^2
.adt_batch_max_output <- 32 * 1024^2

.adt_batch_bytes <- function(message) {
  if (is_scalar_text(message) && is.null(attributes(message))) {
    if (nchar(message,type="bytes") > .adt_batch_max_message)
      hl7v2_error("input_limit")
    bytes <- charToRaw(enc2utf8(message))
  } else if (is.raw(message) && is.null(attributes(message))) bytes <- message
  else hl7v2_error("invalid_input")
  if (!length(bytes) || length(bytes) > .adt_batch_max_message)
    hl7v2_error("input_limit")
  bytes
}
.adt_batch_write_input <- function(bytes, path) {
  con <- file(path,open="wb")
  on.exit(close(con),add=TRUE)
  writeBin(.adt_batch_magic,con)
  writeBin(as.integer(length(bytes)),con,size=4L,endian="big")
  for (msg in bytes) {
    writeBin(as.integer(length(msg)),con,size=4L,endian="big")
    writeBin(msg,con)
  }
  invisible(TRUE)
}
.adt_batch_exact <- function(con, n) {
  data <- readBin(con,"raw",n=as.integer(n))
  if (length(data)!=n) hl7v2_error("runner_batch_frame_invalid")
  data
}
.adt_batch_u32 <- function(con) {
  bytes <- .adt_batch_exact(con,4L)
  # R numeric can represent all u32 exactly; never allocate from an unchecked
  # length. Count/frame bounds are checked before reading any payload.
  sum(as.integer(bytes)*c(16777216,65536,256,1))
}
.adt_batch_error_record <- function(text) {
  if (nchar(text,type="bytes") > 8192L)
    hl7v2_error("runner_batch_frame_invalid")
  x <- hl7v2_json(text)
  # Native mapping and parser error objects are explicit and disjoint.
  mapping <- hl7v2_object(x,c("error","segment","field"))
  parsing <- hl7v2_object(x,c("error","segmentIndex","field"))
  if (!mapping && !parsing) hl7v2_error("runner_batch_frame_invalid")
  parse_codes <- c("InvalidLimits","MessageTooLarge","InvalidFrame","MissingMsh",
    "InvalidDelimiters","InvalidSegment","TooManySegments","TooManyFields",
    "TooManyRepetitions","TooManyComponents","TooManySubcomponents",
    "UnterminatedEscape","UnsupportedEscape","UnsupportedCharset",
    "InvalidControlCharacter","MissingMessageType","MissingVersion")
  map_codes <- c("unmapped_field","unsupported_repetition","unsupported_component",
    "explicit_null","missing_required","unsupported_version","unsupported_event",
    "unsupported_segment_sequence","synthetic_scope","unsupported_structure",
    "invalid_date","event_mismatch","invalid_set_id","unsupported_identifier",
    "unmapped_gender","unsupported_class")
  if (!is_scalar_text(x[["error"]]) ||
      !x[["error"]] %in% (if (mapping) map_codes else parse_codes))
    hl7v2_error("runner_batch_frame_invalid")
  field <- x[["field"]]
  position <- function(z,max) is.null(z) ||
    (is.numeric(z) && length(z)==1L && !is.na(z) && is.finite(z) &&
      z>=0 && z<=max && z==floor(z))
  if (!position(field,128L))
    hl7v2_error("runner_batch_frame_invalid")
  if (mapping) {
    segment <- x[["segment"]]
    if (!is_scalar_text(segment) ||
        !segment %in% c("MSH","EVN","PID","PV1","message") ||
        is.null(field))
      hl7v2_error("runner_batch_frame_invalid")
    segment_index <- NULL
  } else {
    segment <- NULL
    segment_index <- x[["segmentIndex"]]
    if (!position(segment_index,511L)) hl7v2_error("runner_batch_frame_invalid")
  }
  err <- tryCatch(hl7v2_runner_error(text),fhirbuild_hl7v2_error=identity)
  if (!inherits(err,"fhirbuild_hl7v2_error") || identical(err$code,"runner_failed"))
    hl7v2_error("runner_batch_frame_invalid")
  # Only the existing runner-error whitelist plus checked numeric positions
  # survive. No arbitrary native message, identifier or byte payload in ledger.
  list(code=err$code,segment=if (is.null(segment)) NA_character_ else segment,
       field=if (is.null(field)) NA_integer_ else as.integer(field),
       segment_index=if (is.null(segment_index)) NA_integer_ else as.integer(segment_index))
}

.adt_batch_parse_output <- function(path, bytes, digests, adapter, runner_sha256) {
  n <- length(bytes)
  size <- file.info(path)$size
  if (length(size)!=1L || is.na(size) || size<=0 || size>.adt_batch_max_output)
    hl7v2_error("runner_batch_output_limit")
  con <- file(path,open="rb")
  on.exit(close(con),add=TRUE)
  if (!identical(.adt_batch_exact(con,length(.adt_result_magic)),.adt_result_magic) ||
      .adt_batch_u32(con)!=n)
    hl7v2_error("runner_batch_frame_invalid")
  ledger <- data.frame(index=seq_len(n),input_sha256=digests,
    status=rep("rejected",n),error_code=rep(NA_character_,n),
    segment=rep(NA_character_,n),field=rep(NA_integer_,n),
    segment_index=rep(NA_integer_,n),stringsAsFactors=FALSE)
  records <- vector("list",n)
  patients <- visits <- rep(NA_character_,n)
  for (i in seq_len(n)) {
    status <- as.integer(.adt_batch_exact(con,1L))
    if (!status %in% c(0L,1L)) hl7v2_error("runner_batch_frame_invalid")
    digest <- paste0(sprintf("%02x",as.integer(.adt_batch_exact(con,32L))),collapse="")
    if (!identical(digest,digests[[i]])) hl7v2_error("runner_batch_input_mismatch")
    len <- .adt_batch_u32(con)
    if (len<=0 || len>.adt_batch_max_frame_output ||
        (status==1L && len>8192L)) hl7v2_error("runner_batch_frame_invalid")
    raw_json <- .adt_batch_exact(con,len)
    if (any(raw_json==as.raw(0)) || utils::tail(raw_json,1L)!=as.raw(10L) ||
        any(utils::head(raw_json,-1L) %in% as.raw(c(10L,13L))))
      hl7v2_error("runner_batch_frame_invalid")
    text <- rawToChar(raw_json)
    if (!isTRUE(validUTF8(text))) hl7v2_error("runner_batch_frame_invalid")
    if (status==0L) {
      # Reuse BOTH exact single-message postconditions, including independent
      # identity/name/date/gender/event binding and graph closure checks.
      parsed <- hl7v2_json(text)
      hl7v2_validate(parsed,adapter,digests[[i]])
      hl7v2_source_check(bytes[[i]],parsed)
      patients[[i]] <- parsed[["bundle"]][["entry"]][[1L]][["resource"]][["id"]]
      visits[[i]] <- parsed[["bundle"]][["entry"]][[2L]][["resource"]][["id"]]
      parsed$runner_sha256 <- runner_sha256
      parsed$json <- text
      records[[i]] <- parsed
      ledger$status[[i]] <- "accepted"
    } else {
      err <- .adt_batch_error_record(text)
      ledger$error_code[[i]] <- err$code
      ledger$segment[[i]] <- err$segment
      ledger$field[[i]] <- err$field
      ledger$segment_index[[i]] <- err$segment_index
    }
  }
  # Exact number of output records, no trailing bytes or hidden frames.
  if (length(readBin(con,"raw",n=1L))) hl7v2_error("runner_batch_frame_invalid")
  # Reject every accepted candidate sharing a Patient or Encounter key with
  # another accepted candidate in this invocation. Repeated patients can be
  # legitimate history in real data; this synthetic adapter must not reconcile
  # or silently choose a winner. No cross-call state or identity matching.
  repeated <- function(keys) !is.na(keys) &
    (duplicated(keys) | duplicated(keys,fromLast=TRUE))
  duplicate <- repeated(patients) | repeated(visits)
  if (any(duplicate)) {
    ledger$status[duplicate] <- "rejected"
    ledger$error_code[duplicate] <- "duplicate_batch_identity"
    records[duplicate] <- rep(list(NULL),sum(duplicate))
  }
  list(ledger=ledger,records=records)
}

#' Transform a bounded list of synthetic HL7 v2.5.1 ADT messages to R4 previews.
build_hl7v2_batch <- function(messages, runner, runner_sha256,
                              target = "4.0.1") {
  adapter <- hl7v2_adapter(target)
  if (!is.list(messages) || !is.null(attributes(messages)) ||
      length(messages)<1L || length(messages)>.adt_batch_max_count)
    hl7v2_error("batch_input_count")
  if (missing(runner_sha256) || !is_scalar_text(runner_sha256) ||
      !grepl("^[0-9a-f]{64}$",runner_sha256)) hl7v2_error("runner_pin_required")
  # Validate the complete request before launching any process. Invalid list
  # shapes, zero/oversize messages and aggregate budget overflow fail the
  # invocation, not a partial batch. Malformed *bounded ER7* gets a ledger row.
  sizes <- numeric(length(messages))
  bytes <- vector("list",length(messages))
  total <- 0
  for (i in seq_along(messages)) {
    bytes[[i]] <- .adt_batch_bytes(messages[[i]])
    sizes[[i]] <- length(bytes[[i]])
    total <- total+sizes[[i]]
    if (total>.adt_batch_max_input) hl7v2_error("batch_input_limit")
  }
  if (!is_scalar_text(runner) || !file.exists(runner) || dir.exists(runner) ||
      file.access(runner,1L)!=0L) hl7v2_error("runner_unavailable")
  if (!requireNamespace("digest",quietly=TRUE)) hl7v2_error("optional_dependency_unavailable")
  windows <- identical(.Platform$OS.type,"windows")
  if (windows) hl7v2_windows_require(runner,runner_sha256)
  else if (.Platform$OS.type!="unix" || !file.exists("/bin/sh"))
    hl7v2_error("runner_platform_unsupported")
  exe <- tryCatch(normalizePath(runner,mustWork=TRUE),
                  error=function(e) hl7v2_error("runner_unavailable"))
  folder <- tempfile("fhirbuild-native-batch-")
  if (!dir.create(folder,mode="0700")) hl7v2_error("local_io")
  on.exit(unlink(folder,recursive=TRUE),add=TRUE)
  size <- file.info(exe)$size
  if (is.na(size) || size<=0L || size>64*1024^2) hl7v2_error("runner_size")
  binary <- file.path(folder,if(windows) "runner.exe" else "runner")
  if (!file.copy(exe,binary,overwrite=FALSE) || (!windows && !Sys.chmod(binary,"0700")))
    hl7v2_error("runner_unavailable")
  actual <- digest::digest(binary,file=TRUE,algo="sha256")
  if (!identical(actual,runner_sha256)) hl7v2_error("runner_hash_mismatch")
  if (windows) hl7v2_windows_pe(binary)
  digests <- vapply(bytes,function(x)
    digest::digest(x,algo="sha256",serialize=FALSE),character(1))
  input <- file.path(folder,"input")
  output <- file.path(folder,"output")
  errors <- file.path(folder,"error")
  status <- tryCatch({
    .adt_batch_write_input(bytes,input)
    if (!windows && !Sys.chmod(input,"0600")) hl7v2_error("local_io")
    if (windows) hl7v2_windows_run(binary,"--batch-v1",input,output,errors,60L,
                                  .adt_batch_max_output,"runner_batch_output_limit")
    else suppressWarnings(system2("/bin/sh",
      args=c("-c",shQuote('ulimit -f 65536 || exit 125; exec "$1" --batch-v1'),
             "fhirbuild-runner",shQuote(binary)),
      stdin=input,stdout=output,stderr=errors,timeout=60L))
  },error=function(e) {
    if (inherits(e,"fhirbuild_hl7v2_error")) stop(e)
    hl7v2_error("runner_batch_failed")
  })
  if (!identical(as.integer(status),0L)) {
    if (identical(as.integer(status),124L)) hl7v2_error("runner_timeout")
    if (identical(as.integer(status),125L)) hl7v2_error("runner_limit_unavailable")
    # A failed or truncated process is a whole-batch failure. Never return
    # or reflect stderr from a failed native execution.
    hl7v2_error("runner_batch_failed")
  }
  # Even binary stderr with NUL bytes is forbidden.
  err_size <- file.info(errors)$size
  if (length(err_size)!=1L || is.na(err_size) || err_size!=0)
    hl7v2_error("runner_contract_failure")
  result <- tryCatch(.adt_batch_parse_output(output,bytes,digests,adapter,actual),
    error=function(e) {
      if (inherits(e,"fhirbuild_hl7v2_error")) stop(e)
      hl7v2_error("runner_batch_frame_invalid")
    })
  list(protocol="FBADT-BATCH-V1",target=target,mapping=adapter,
       runner_sha256=actual,identity_scope="invocation_only_no_cross_call_state",
       scope="bounded synthetic ADT previews; no clinical conformance or reconciliation",
       ledger=result$ledger,records=result$records)
}
