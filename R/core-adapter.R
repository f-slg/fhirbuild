# Optional candidate integration. No duplicate model parsing in this path.
core_model_candidate <- "05c2a73b8d82678a2fbaabf9ca66baee63d4e351"
core_datatype_candidate <- "2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653"
core_multirelease_candidate <- "970ca940f6e3b1ba58de8722de98bbb8967b83da"

assert_core_candidate <- function(candidate_sha) {
  if (!is_scalar_text(candidate_sha) || !candidate_sha %in% c(core_model_candidate, core_datatype_candidate, core_multirelease_candidate))
    model_error("core_candidate_pin_required")
  if (!requireNamespace("fhircore", quietly = TRUE))
    model_error("core_candidate_unavailable")
  if (!identical(as.character(utils::packageVersion("fhircore")), "0.0.0.9000"))
    model_error("core_candidate_version_mismatch")
  desc <- utils::packageDescription("fhircore")
  # Remote installation may record a git hash; if it does, check it.
  # Source installs do not attest git provenance; the caller must verify
  # checkout SHA before installation (CI does this explicitly).
  if (!is.null(desc$RemoteSha) && !identical(desc$RemoteSha, candidate_sha))
    model_error("core_candidate_hash_mismatch")
  invisible(TRUE)
}

#' List official observed resource names through the shared core candidate.
build_core_observed <- function(version, candidate_sha) {
  assert_core_candidate(candidate_sha)
  fhircore::core_observed_model_catalog(version)
}

#' Open a shared candidate model handle from trusted local extracted files.
build_core_model <- function(directory, version, candidate_sha, max_cached = 8L) {
  assert_core_candidate(candidate_sha)
  # Read candidate's single observed pin table; no copied fingerprints or
  # catalogue in fhirbuild. DSTU1 has only a legacy inventory, no model import.
  meta <- utils::read.csv(system.file("extdata", "model-observed-packages.csv",
    package = "fhircore", mustWork = TRUE), stringsAsFactors = FALSE)
  i <- match(version, meta$version)
  if (!is_scalar_text(version) || length(i) != 1L || is.na(i))
    model_error("unsupported_core_model_version")
  pin <- meta$manifest_fingerprint[[i]]
  handle <- fhircore::core_model_open(directory, version, pin,
                                      max_cached = max_cached)
  structure(list(handle = handle, candidate_sha = candidate_sha,
                 version = version, package = handle$package_id,
                 manifest_fingerprint = handle$manifest_fingerprint,
                 scope = "shared base schema metadata; not FHIR construction or validation"),
            class = "fhirbuild_core_model")
}

#' Retrieve shared core candidate catalog metadata.
build_core_catalog <- function(model) {
  if (!inherits(model, "fhirbuild_core_model")) model_error("invalid_core_model")
  assert_core_candidate(model$candidate_sha)
  model$handle$catalog
}

#' Retrieve shared core candidate's base element metadata.
build_core_elements <- function(model, resource) {
  if (!inherits(model, "fhirbuild_core_model")) model_error("invalid_core_model")
  assert_core_candidate(model$candidate_sha)
  fhircore::core_model_elements(model$handle, resource, allow_abstract = FALSE)
}
