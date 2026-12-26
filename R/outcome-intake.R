# Intake of caller-reviewed evidence, not validator execution or an attestation.
outcome_error <- function(code) {
  fail("Offline validation evidence rejected; no diagnostic report emitted.",
       "fhirbuild_outcome_error", code = code)
}
outcome_sha <- function(x) digest::digest(x, algo = "sha256", serialize = FALSE)
outcome_pin <- function(x) is_scalar_text(x) && nchar(x, type = "bytes") == 64L && grepl("^[0-9a-f]{64}$", x)
outcome_object <- function(x, required, optional = character()) {
  is.list(x) && !is.null(names(x)) && !anyDuplicated(names(x)) &&
    all(required %in% names(x)) && all(names(x) %in% c(required, optional))
}
outcome_array <- function(x) is.list(x) && is.null(names(x)) && length(x) > 0L
outcome_json <- function(bytes, limit) {
  # Raw literal only: neither filenames nor URLs are accepted by the parser.
  if (!is.raw(bytes) || !length(bytes) || length(bytes) > limit ||
      any(bytes == as.raw(0))) outcome_error("invalid_bytes")
  txt <- rawToChar(bytes)
  Encoding(txt) <- "UTF-8"
  if (!validUTF8(txt) || !startsWith(trimws(txt), "{"))
    outcome_error("invalid_json")
  # Bound nesting before JSON parsing, respecting quotes and escapes.
  structural <- which(bytes %in% as.raw(c(34, 92, 123, 125, 91, 93)))
  depth <- 0L; quoted <- FALSE; skip <- 0L
  for (i in structural) {
    if (i <= skip) next
    b <- as.integer(bytes[[i]])
    if (quoted && b == 92L) { skip <- i + 1L; next }
    if (b == 34L) { quoted <- !quoted; next }
    if (quoted) next
    if (b %in% c(123L,91L)) depth <- depth + 1L
    if (b %in% c(125L,93L)) depth <- depth - 1L
    if (depth > 48L || depth < 0L) outcome_error("json_depth_limit")
  }
  if (quoted || depth != 0L) outcome_error("invalid_json")
  x <- tryCatch(jsonlite::parse_json(txt, simplifyVector = FALSE),
                error = function(e) outcome_error("invalid_json"))
  count <- 0L
  walk <- function(y) {
    count <<- count + 1L
    if (count > 50000L) outcome_error("json_node_limit")
    if (is.list(y)) {
      nm <- names(y)
      if (!is.null(nm) && (anyNA(nm) || any(!nzchar(nm)) || anyDuplicated(nm)))
        outcome_error("duplicate_or_empty_json_key")
      if (!is.null(nm) && "modifierExtension" %in% nm)
        outcome_error("unsupported_modifier")
      for (z in y) walk(z)
    }
  }
  walk(x)
  x
}

outcome_severities <- c("fatal","error","warning","information")
# R4 required issue-type code binding, not terminology expansion or validation.
outcome_codes <- c("invalid","structure","required","value","invariant",
  "security","login","unknown","expired","forbidden","suppressed","processing",
  "not-supported","duplicate","multiple-matches","not-found","deleted","too-long",
  "code-invalid","extension","too-costly","business-rule","conflict","transient",
  "lock-error","no-store","exception","timeout","incomplete","throttled","informational")

#' Inspect an exact, locally supplied R4 OperationOutcome evidence record.
build_outcome_report <- function(bundle, outcome, manifest, expected_manifest_sha256) {
  if (!requireNamespace("digest", quietly = TRUE))
    outcome_error("optional_dependency_unavailable")
  if (!outcome_pin(expected_manifest_sha256) || !is.raw(manifest) ||
      !length(manifest) || length(manifest) > 16384L ||
      !identical(outcome_sha(manifest), expected_manifest_sha256))
    outcome_error("manifest_hash_mismatch")
  m <- outcome_json(manifest, 16384L)
  if (!outcome_object(m, c("contract","fixture_kind","fhir_version","model_manifest_sha256",
                          "validator","input_sha256","outcome_sha256")) ||
      !identical(m$contract,"offline-r4-outcome-v1") ||
      !identical(m$fhir_version,"4.0.1") ||
      !identical(m$model_manifest_sha256,
        "610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245") ||
      !outcome_pin(m$input_sha256) || !outcome_pin(m$outcome_sha256) ||
      !outcome_object(m$validator,c("engine","version","artifact_sha256","configuration_sha256")) ||
      !outcome_pin(m$validator$artifact_sha256) ||
      !outcome_pin(m$validator$configuration_sha256))
    outcome_error("unsupported_evidence_contract")
  official <- identical(m$fixture_kind,"official-offline-artifact")
  toy <- identical(m$fixture_kind,"synthetic-toy")
  if (official) {
    if (!identical(m$validator$engine,"HL7 Validator") ||
        !identical(m$validator$version,"7.0.11") ||
        !identical(m$validator$artifact_sha256,
          "db028266d7aab261abd72b586aa24e9846600e67f5337439d04a1e2d312ba4ec"))
      outcome_error("validator_pin_mismatch")
  } else if (!toy || !identical(m$validator$engine,"synthetic-toy") ||
             !identical(m$validator$version,"1"))
    outcome_error("unsupported_evidence_contract")
  if (!is.raw(bundle) || !length(bundle) || length(bundle) > 4L*1024L*1024L ||
      !identical(outcome_sha(bundle),m$input_sha256))
    outcome_error("input_hash_mismatch")
  if (!is.raw(outcome) || !length(outcome) || length(outcome) > 1024L*1024L ||
      !identical(outcome_sha(outcome),m$outcome_sha256))
    outcome_error("outcome_hash_mismatch")
  b <- outcome_json(bundle,4L*1024L*1024L)
  o <- outcome_json(outcome,1024L*1024L)
  if (!outcome_object(b,c("resourceType","type","entry"),c("id","meta","timestamp")) ||
      !identical(b$resourceType,"Bundle") || !identical(b$type,"collection") ||
      !outcome_array(b$entry) || length(b$entry)>1000L ||
      !all(vapply(b$entry,outcome_object,logical(1),required=c("fullUrl","resource"))))
    outcome_error("unsupported_bundle")
  rs <- lapply(b$entry,function(entry) entry$resource)
  # Explicit synthetic REST root avoids accidental remote identity inference.
  if (!all(vapply(seq_along(rs),function(i) {
    x <- rs[[i]]
    is.list(x) && is_scalar_text(x[["resourceType"]]) &&
      is_scalar_text(x[["id"]]) && grepl("^DEMO-[A-Za-z0-9.-]{1,59}$",x[["id"]]) &&
      identical(b$entry[[i]]$fullUrl,paste0("https://example.invalid/fhir/",
                         x[["resourceType"]],"/",x[["id"]]))
  },logical(1)))) outcome_error("unsupported_bundle_identity")
  if (!outcome_object(o,c("resourceType","issue"),c("id","meta","text","language","extension")) ||
      !identical(o$resourceType,"OperationOutcome") ||
      !outcome_array(o$issue) || length(o$issue)>5000L)
    outcome_error("unsupported_operation_outcome")
  issue_text_array <- function(x) outcome_array(x) &&
    all(vapply(x,is_scalar_text,logical(1)))
  for (issue in o$issue) {
    if (!outcome_object(issue,c("severity","code"),
                        c("id","extension","details","diagnostics","location","expression")) ||
        !is_scalar_text(issue$severity) || !issue$severity %in% outcome_severities ||
        !is_scalar_text(issue$code) || !issue$code %in% outcome_codes ||
        ("details" %in% names(issue) &&
          !outcome_object(issue$details,character(),c("coding","text","id","extension"))) ||
        ("diagnostics" %in% names(issue) && !is_scalar_text(issue$diagnostics)) ||
        ("location" %in% names(issue) && !issue_text_array(issue$location)) ||
        ("expression" %in% names(issue) && !issue_text_array(issue$expression)))
      outcome_error("unsupported_issue")
  }
  severity <- vapply(o$issue,function(x) x$severity,character(1))
  codes <- vapply(o$issue,function(x) x$code,character(1))
  counts <- stats::setNames(as.integer(table(factor(severity,levels=outcome_severities))),
                             outcome_severities)
  graph <- tryCatch(inspect_graph(rs,"allow_external"),error=function(e)e)
  if (inherits(graph,"error")) {
    refs <- if (is.data.frame(graph$references)) graph$references else NULL
    closed <- FALSE; graph_state <- "unsupported_or_invalid"
  } else {
    refs <- graph$references
    closed <- all(refs$resolution %in% c("local","contained","containing","history_local"))
    graph_state <- if (closed) "closed_literal_graph" else "unresolved_literal_graph"
  }
  # Do not downgrade or erase validator errors. Warnings require review,
  # even when literal graph closes. No result authorizes a clinical action.
  blocked <- !closed || counts[["fatal"]] + counts[["error"]] > 0L
  state <- if (blocked) "quarantine" else if (counts[["warning"]]>0L)
    "review_warnings" else "no_reported_errors"
  list(state=state,graph_state=graph_state,closed_literal_graph=closed,
       counts=counts,issue_index=data.frame(index=seq_along(severity),
         severity=severity,code=codes,stringsAsFactors=FALSE),
       issues=o$issue,outcome=o,original_outcome_bytes=outcome,
       references=refs,provenance=m,manifest_sha256=expected_manifest_sha256,
       input_sha256=m$input_sha256,outcome_sha256=m$outcome_sha256,
       evidence_status=if(official)"caller_pinned_official_artifact_claim" else "synthetic_toy",
       execution_verified=FALSE,clinical_validation=FALSE,remote_writes=FALSE)
}
