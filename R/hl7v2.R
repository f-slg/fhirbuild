# Experimental synthetic-only native v2 adapter; no automatic install/download.
hl7v2_error <- function(code, segment = NULL, field = NULL) {
  fail("Native HL7 v2 adapter rejected input or failed its contract.",
       "fhirbuild_hl7v2_error", code = code, segment = segment, field = field)
}

hl7v2_adapter <- function(target) {
  # Future versions must have independently implemented mappings/validators;
  # never relabel an R4 Bundle with a different target string.
  if (!is_scalar_text(target) || !identical(target, "4.0.1"))
    hl7v2_error("unsupported_target")
  "synthetic-adt-v1"
}

hl7v2_read <- function(path, limit) {
  size <- file.info(path)$size
  if (length(size) != 1L || is.na(size) || size > limit)
    hl7v2_error("runner_output_limit")
  if (size == 0) return("")
  tryCatch(rawToChar(readBin(path, what = "raw", n = as.integer(size))),
           error = function(e) hl7v2_error("runner_invalid_output"))
}

hl7v2_json <- function(text) {
  if (!is_scalar_text(text) || !startsWith(trimws(text), "{"))
    hl7v2_error("runner_invalid_json")
  tryCatch(jsonlite::parse_json(text, simplifyVector = FALSE),
           error = function(e) hl7v2_error("runner_invalid_json"))
}

hl7v2_object <- function(x, required, optional = character()) {
  is.list(x) && !is.null(names(x)) && !anyDuplicated(names(x)) &&
    all(required %in% names(x)) && all(names(x) %in% c(required, optional))
}

hl7v2_id <- function(x) {
  is_scalar_text(x) && grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", x)
}

hl7v2_validate <- function(out, adapter, input_sha256) {
  if (!is.list(out) || !identical(out$input_sha256, input_sha256))
    hl7v2_error("runner_input_mismatch")
  valid <- function() {
    if (!hl7v2_object(out, c("input_sha256", "target", "mapping", "unmapped",
                             "transportMetadataNotMapped", "bundle")) ||
        !identical(out$target, "4.0.1") || !identical(out$mapping, adapter) ||
        !identical(out$unmapped, list()) ||
        !identical(unlist(out$transportMetadataNotMapped, use.names = FALSE),
          c("MSH-1..7", "MSH-10..12", "MSH-18", "EVN-1..2", "PID-1", "PV1-1")))
      return(FALSE)
    b <- out$bundle
    if (!hl7v2_object(b, c("resourceType", "type", "entry")) ||
        !identical(b$resourceType, "Bundle") || !identical(b$type, "collection") ||
        !is.list(b$entry) || !is.null(names(b$entry)) || length(b$entry) != 2L ||
        !all(vapply(b$entry, hl7v2_object, logical(1),
                    required = c("fullUrl", "resource")))) return(FALSE)
    p <- b$entry[[1L]]$resource
    e <- b$entry[[2L]]$resource
    if (!hl7v2_object(p, c("resourceType", "id", "identifier"),
                      c("name", "birthDate", "gender")) ||
        !hl7v2_object(e, c("resourceType", "id", "identifier", "status",
                            "class", "subject")) ||
        !identical(p$resourceType, "Patient") ||
        !identical(e$resourceType, "Encounter") ||
        !hl7v2_id(p$id) || !hl7v2_id(e$id)) return(FALSE)
    check_id <- function(r, kind) {
      x <- r$identifier
      is.list(x) && is.null(names(x)) && length(x) == 1L &&
        hl7v2_object(x[[1L]], c("system", "value")) &&
        identical(x[[1L]]$system, paste0("https://example.invalid/", kind, "-id")) &&
        identical(x[[1L]]$value, r$id)
    }
    if (!check_id(p, "patient") || !check_id(e, "visit")) return(FALSE)
    if ("name" %in% names(p)) {
      x <- p$name
      if (!is.list(x) || !is.null(names(x)) || length(x) != 1L ||
          !hl7v2_object(x[[1L]], c("family", "given")) ||
          !is_scalar_text(x[[1L]]$family) || !startsWith(x[[1L]]$family, "Demo") ||
          !is.list(x[[1L]]$given) || !is.null(names(x[[1L]]$given)) ||
          length(x[[1L]]$given) != 1L ||
          !is_scalar_text(x[[1L]]$given[[1L]]) ||
          !startsWith(x[[1L]]$given[[1L]], "Demo")) return(FALSE)
    }
    if ("birthDate" %in% names(p) &&
        (!is_scalar_text(p$birthDate) ||
         !grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", p$birthDate) ||
         is.na(as.Date(p$birthDate, format = "%Y-%m-%d")) ||
         !identical(format(as.Date(p$birthDate), "%Y-%m-%d"), p$birthDate))) return(FALSE)
    if ("gender" %in% names(p) &&
        (!is_scalar_text(p$gender) ||
         !p$gender %in% c("male", "female", "other", "unknown"))) return(FALSE)
    if (!hl7v2_object(e$class, c("system", "code")) ||
        !identical(e$class$system, "http://terminology.hl7.org/CodeSystem/v3-ActCode") ||
        !is_scalar_text(e$status) || !is_scalar_text(e$class$code) ||
        !paste(e$status, e$class$code) %in% c("in-progress IMP", "planned AMB") ||
        !hl7v2_object(e$subject, "reference") ||
        !identical(e$subject$reference, paste0("Patient/", p$id))) return(FALSE)
    urls <- c(paste0("https://example.invalid/fhir/Patient/", p$id),
              paste0("https://example.invalid/fhir/Encounter/", e$id))
    if (!identical(vapply(b$entry, function(x) x$fullUrl, character(1)), urls))
      return(FALSE)
    checked <- inspect_graph(list(p, e), "closed")
    identical(checked$keys, c(paste0("Patient/", p$id), paste0("Encounter/", e$id))) &&
      nrow(checked$references) == 1L &&
      identical(checked$references$resolution, "local")
  }
  ok <- tryCatch(valid(), error = function(e) FALSE)
  if (!isTRUE(ok)) hl7v2_error("runner_contract_failure")
  invisible(TRUE)
}

hl7v2_runner_error <- function(text) {
  # Whitelist structured codes/positions; never propagate native stdout/stderr,
  # input values, paths or arbitrary messages into R conditions.
  x <- tryCatch(hl7v2_json(text), error = function(e) NULL)
  codes <- c("input_io", "InvalidLimits", "MessageTooLarge", "InvalidFrame",
    "MissingMsh", "InvalidDelimiters", "InvalidSegment", "TooManySegments",
    "TooManyFields", "TooManyRepetitions", "TooManyComponents",
    "TooManySubcomponents", "UnterminatedEscape", "UnsupportedEscape",
    "UnsupportedCharset", "InvalidControlCharacter", "MissingMessageType",
    "MissingVersion", "unmapped_field", "unsupported_repetition",
    "unsupported_component", "explicit_null", "missing_required",
    "unsupported_version", "unsupported_event", "unsupported_segment_sequence",
    "synthetic_scope", "unsupported_structure", "invalid_date", "event_mismatch",
    "invalid_set_id", "unsupported_identifier", "unmapped_gender", "unsupported_class")
  if (!is.list(x) || !is_scalar_text(x$error) || !x$error %in% codes)
    hl7v2_error("runner_failed")
  s <- x$segment
  if (!is_scalar_text(s) || !s %in% c("MSH", "EVN", "PID", "PV1", "message")) s <- NULL
  f <- x$field
  if (!is.numeric(f) || length(f) != 1L || is.na(f) ||
      !is.finite(f) || f < 0 || f > 128 || f != floor(f)) f <- NULL
  hl7v2_error(x$error, s, f)
}

# Independently compare critical fields of successful canonical-delimiter
# synthetic ER7. Do not attempt a second full HL7 parser here.
hl7v2_source_check <- function(bytes, parsed) {
  ok <- tryCatch({
    text <- rawToChar(bytes)
    lines <- sub("^\n", "", strsplit(text, "\r", fixed = TRUE)[[1L]])
    lines <- lines[nzchar(lines)]
    if (length(lines) != 4L || !startsWith(lines[[1L]], "MSH|^~\\&|") ||
        !startsWith(lines[[3L]], "PID|") || !startsWith(lines[[4L]], "PV1|"))
      FALSE
    else {
      split <- function(i) strsplit(lines[[i]], "|", fixed = TRUE)[[1L]]
      at <- function(xs, field) if (length(xs) >= field + 1L) xs[[field+1L]] else ""
      pid <- split(3L); pv <- split(4L); msh <- split(1L)
      p <- parsed$bundle$entry[[1L]]$resource
      e <- parsed$bundle$entry[[2L]]$resource
      ident <- function(x) strsplit(x, "^", fixed = TRUE)[[1L]][[1L]]
      # Decode only the tokenizer's five supported literal separator escapes,
      # once, with no recursive expansion.
      decode <- function(x) {
        z <- strsplit(enc2utf8(x), "", fixed = TRUE)[[1L]]
        out <- character(); i <- 1L
        esc <- c(F="|",S="^",R="~",T="&",E="\\")
        while (i <= length(z)) {
          if (identical(z[[i]], "\\")) {
            if (i + 2L > length(z) || !identical(z[[i+2L]], "\\") ||
                !z[[i+1L]] %in% names(esc)) stop("invalid escape")
            out <- c(out, unname(esc[z[[i+1L]]]))
            i <- i + 3L
          } else {
            out <- c(out,z[[i]])
            i <- i + 1L
          }
        }
        paste0(out,collapse="")
      }
      name <- at(pid,5L)
      expected_name <- NULL
      if (nzchar(name)) {
        pieces <- strsplit(name,"^",fixed=TRUE)[[1L]]
        if (length(pieces) != 2L) stop("unsupported name")
        expected_name <- list(list(family=decode(pieces[[1L]]),
                                   given=list(decode(pieces[[2L]]))))
      }
      birth <- at(pid,7L)
      date <- if (nzchar(birth)) paste(substr(birth,1L,4L),substr(birth,5L,6L),
                                      substr(birth,7L,8L),sep="-") else NULL
      g <- at(pid,8L)
      gender <- if (nzchar(g)) unname(c(M="male",F="female",O="other",U="unknown")[g]) else NULL
      # MSH indexing is special: MSH-9 is token 9 (MSH-1 is delimiter).
      event <- strsplit(msh[[9L]], "^", fixed=TRUE)[[1L]][[2L]]
      expected <- if (identical(event,"A01") && identical(at(pv,2L),"I"))
        c("in-progress","IMP") else if (identical(event,"A04") && identical(at(pv,2L),"O"))
        c("planned","AMB") else character()
      identical(ident(at(pid,3L)), p$id) &&
        identical(ident(at(pv,19L)), e$id) &&
        identical(expected_name,p$name) &&
        identical(date,p$birthDate) && identical(gender,p$gender) &&
        identical(expected, c(e$status,e$class$code))
    }
  }, error = function(e) FALSE)
  if (!isTRUE(ok)) hl7v2_error("runner_source_contract_failure")
  invisible(TRUE)
}

#' Transform one synthetic HL7 v2.5.1 ADT message to an R4 collection Bundle.
build_hl7v2 <- function(message, runner, target = "4.0.1", runner_sha256 = NULL) {
  adapter <- hl7v2_adapter(target)
  if (is_scalar_text(message)) {
    if (nchar(message, type = "bytes") > 1048576L) hl7v2_error("input_limit")
    bytes <- charToRaw(enc2utf8(message))
  } else if (is.raw(message)) bytes <- message
  else hl7v2_error("invalid_input")
  if (!length(bytes) || length(bytes) > 1048576L)
    hl7v2_error("input_limit")
  if (!is_scalar_text(runner) || !file.exists(runner) || dir.exists(runner) ||
      file.access(runner, 1L) != 0L) hl7v2_error("runner_unavailable")
  if (!requireNamespace("digest", quietly = TRUE)) hl7v2_error("optional_dependency_unavailable")
  windows <- identical(.Platform$OS.type,"windows")
  if (windows) hl7v2_windows_require(runner,runner_sha256)
  else if (.Platform$OS.type != "unix" || !file.exists("/bin/sh"))
    hl7v2_error("runner_platform_unsupported")
  exe <- tryCatch(normalizePath(runner, mustWork = TRUE),
                  error = function(e) hl7v2_error("runner_unavailable"))
  folder <- tempfile("fhirbuild-native-")
  if (!dir.create(folder, mode = "0700")) hl7v2_error("local_io")
  on.exit(unlink(folder, recursive = TRUE), add = TRUE)
  # Execute a pinned private copy: no path swap after hash verification.
  size <- file.info(exe)$size
  if (is.na(size) || size <= 0L || size > 64 * 1024^2)
    hl7v2_error("runner_size")
  binary <- file.path(folder, if(windows) "runner.exe" else "runner")
  if (!file.copy(exe, binary, overwrite = FALSE) || (!windows && !Sys.chmod(binary, "0700")))
    hl7v2_error("runner_unavailable")
  actual_runner_sha256 <- digest::digest(binary, file = TRUE, algo = "sha256")
  if (!is.null(runner_sha256) && (!is_scalar_text(runner_sha256) ||
      !identical(runner_sha256, actual_runner_sha256)))
    hl7v2_error("runner_hash_mismatch")
  if (windows) hl7v2_windows_pe(binary)
  input_sha256 <- digest::digest(bytes, algo = "sha256", serialize = FALSE)
  input <- file.path(folder, "input")
  output <- file.path(folder, "output")
  errors <- file.path(folder, "error")
  status <- tryCatch({
    writeBin(bytes, input)
    if (.Platform$OS.type == "unix") Sys.chmod(input, "0600")
    if (windows) hl7v2_windows_run(binary,character(),input,output,errors,10L,4194304L,"runner_output_limit")
    else suppressWarnings(system2("/bin/sh",
      args = c("-c", shQuote('ulimit -f 8192 || exit 125; exec "$1"'),
               "fhirbuild-runner", shQuote(binary)),
      stdin = input, stdout = output, stderr = errors, timeout = 10L))
  }, error = function(e) {
    if (inherits(e,"fhirbuild_hl7v2_error")) stop(e)
    hl7v2_error("runner_failed")
  })
  if (!identical(as.integer(status), 0L)) {
    if (identical(as.integer(status), 124L)) hl7v2_error("runner_timeout")
    if (identical(as.integer(status), 125L)) hl7v2_error("runner_limit_unavailable")
    hl7v2_runner_error(hl7v2_read(errors, 8192L))
  }
  if (nzchar(hl7v2_read(errors, 8192L))) hl7v2_error("runner_contract_failure")
  raw_json <- hl7v2_read(output, 4194304L)
  parsed <- hl7v2_json(raw_json)
  hl7v2_validate(parsed, adapter, input_sha256)
  hl7v2_source_check(bytes, parsed)
  parsed$runner_sha256 <- actual_runner_sha256
  parsed$json <- raw_json
  parsed
}
