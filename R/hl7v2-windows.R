# Windows-only secure bounded pipe transport. Unix's existing file-limit
# shell path is unchanged. The caller explicitly trusts a local executable
# identified by exact SHA; this is not a sandbox for arbitrary programs.
hl7v2_windows_require <- function(runner, runner_sha256) {
  if (!is_scalar_text(runner_sha256) || !grepl("^[0-9a-f]{64}$",runner_sha256))
    hl7v2_error("runner_pin_required")
  if (!grepl("[.]exe$",runner,ignore.case=TRUE))
    hl7v2_error("runner_unavailable")
  if (!requireNamespace("processx",quietly=TRUE) ||
      utils::packageVersion("processx") < "3.8.6")
    hl7v2_error("optional_dependency_unavailable")
  required <- c("poll_io","read_output_bytes","read_error_bytes","is_incomplete_output",
                "is_incomplete_error","is_alive","get_exit_status","kill","kill_tree")
  if (!all(required %in% names(processx::process$public_methods)))
    hl7v2_error("runner_limit_unavailable")
  invisible(TRUE)
}

hl7v2_windows_pe <- function(binary) {
  # Direct invocation of a copied native executable, never cmd/bat or shell.
  # PE magic is a format guard, not authenticity (the SHA pin is mandatory).
  magic <- tryCatch(readBin(binary,what="raw",n=2L),error=function(e)raw())
  if (!identical(magic,charToRaw("MZ"))) hl7v2_error("runner_unavailable")
  invisible(TRUE)
}

hl7v2_windows_run <- function(binary, args, input, output, errors, timeout,
                               max_output, output_limit_code) {
  # Writes to local result files only under caps, reading raw bytes directly
  # from both OS pipes. Never redirect child output to unbounded files or
  # collect unlimited output via run()/read_all().
  p <- NULL
  out <- err <- NULL
  finished <- FALSE
  on.exit({
    if (!is.null(p) && !finished) {
      try(p$kill_tree(),silent=TRUE)
      try(p$kill(),silent=TRUE)
    }
    if (!is.null(out)) try(close(out),silent=TRUE)
    if (!is.null(err)) try(close(err),silent=TRUE)
  },add=TRUE)
  out <- file(output,"wb")
  err <- file(errors,"wb")
  start <- proc.time()[["elapsed"]]
  p <- processx::process$new(
    command=normalizePath(binary,mustWork=TRUE),args=args,
    stdin=input,stdout="|",stderr="|",encoding="binary",
    wd=dirname(binary),cleanup=TRUE,cleanup_tree=TRUE,
    windows_verbatim_args=FALSE,windows_hide_window=TRUE)
  sizes <- c(output=0,error=0)
  repeat {
    remaining <- timeout-(proc.time()[["elapsed"]]-start)
    if (remaining<=0) hl7v2_error("runner_timeout")
    p$poll_io(as.integer(max(1,min(50,remaining*1000))))
    chunks <- list(output=if(p$is_incomplete_output()) p$read_output_bytes(65536L) else raw(),
                   error=if(p$is_incomplete_error()) p$read_error_bytes(8193L) else raw())
    sizes <- sizes+lengths(chunks)
    if (sizes[["output"]]>max_output) hl7v2_error(output_limit_code)
    if (sizes[["error"]]>8192L) hl7v2_error("runner_output_limit")
    if (length(chunks$output)) writeBin(chunks$output,out)
    if (length(chunks$error)) writeBin(chunks$error,err)
    alive <- p$is_alive()
    if (!alive && !p$is_incomplete_output() && !p$is_incomplete_error()) break
    if (!length(chunks$output)&&!length(chunks$error)&&alive) Sys.sleep(0.005)
  }
  status <- p$get_exit_status()
  if (length(status)!=1L||is.na(status)) hl7v2_error("runner_failed")
  close(out); out <- NULL
  close(err); err <- NULL
  finished <- TRUE
  as.integer(status)
}
