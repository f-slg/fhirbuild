# Optional release and explicit exact candidate integration. One central model provider.
core_release_version <- "0.1.0"
core_release_exports <- c("core_model_open","core_model_elements","core_model_releases",
  "core_observed_model_catalog","core_model_manifest","core_model_diff")
assert_core_release <- function() {
  if (!requireNamespace("fhircore",quietly=TRUE))
    model_error("core_release_unavailable")
  if (!identical(as.character(utils::packageVersion("fhircore")),core_release_version))
    model_error("core_release_version_mismatch")
  if (!all(core_release_exports %in% getNamespaceExports("fhircore")) ||
      !all(c("directory","version","expected_manifest","max_cached") %in%
           names(formals(fhircore::core_model_open))) ||
      !all(c("handle","resource_type","allow_abstract") %in%
           names(formals(fhircore::core_model_elements))))
    model_error("core_release_api_mismatch")
  invisible(TRUE)
}
assert_core_provider <- function(candidate_sha) {
  if (is.null(candidate_sha)) assert_core_release() else assert_core_candidate(candidate_sha)
}
core_model_candidate <- "05c2a73b8d82678a2fbaabf9ca66baee63d4e351"
core_datatype_candidate <- "2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653"
core_multirelease_candidate <- "970ca940f6e3b1ba58de8722de98bbb8967b83da"
# Release-metadata candidate includes the independently verified same datatype API.
# Its package has version 0.1.0, unlike the prior 0.0.0.9000 candidate pins.
core_release_integrated_candidate <- "af19c2e66c9910ada47d05b273dc464cea5b518f"
core_terminology_candidate <- "445b4055b0412a659acb28b5ea611d4a5f8111d2"
core_public_r4_terminology_candidate <- "429a67d2ad7d8d9bf42ba85bcd0937fdb763a607"
core_multirelease_pins <- c(core_multirelease_candidate,core_release_integrated_candidate,
                           core_terminology_candidate,core_public_r4_terminology_candidate)

assert_core_candidate <- function(candidate_sha) {
  if (!is_scalar_text(candidate_sha) || !candidate_sha %in% c(core_model_candidate,core_datatype_candidate,core_multirelease_pins))
    model_error("core_candidate_pin_required")
  if (!requireNamespace("fhircore", quietly = TRUE))
    model_error("core_candidate_unavailable")
  expected_version <- if (identical(candidate_sha,core_release_integrated_candidate))
    "0.1.0" else if (candidate_sha %in% c(core_terminology_candidate,core_public_r4_terminology_candidate))
      "0.1.0.9000" else "0.0.0.9000"
  if (!identical(as.character(utils::packageVersion("fhircore")),expected_version))
    model_error("core_candidate_version_mismatch")
  if (identical(candidate_sha,core_release_integrated_candidate)) {
    assert_core_release()
    if (!all(c("core_model_datatypes","core_model_datatype_elements") %in%
             getNamespaceExports("fhircore")))
      model_error("core_datatype_api_mismatch")
  }
  if (candidate_sha %in% c(core_terminology_candidate,core_public_r4_terminology_candidate)) {
    required <- c(core_release_exports,"core_model_datatypes","core_model_datatype_elements",
      "core_terminology_open","core_terminology_manifest","core_terminology_lookup",
      "core_terminology_member","core_terminology_map")
    if (!all(required %in% getNamespaceExports("fhircore")) ||
        !all(c("directory","version","expected_manifest","max_cached") %in%
             names(formals(fhircore::core_model_open))) ||
        !all(c("handle","resource_type","allow_abstract") %in%
             names(formals(fhircore::core_model_elements))))
      model_error("core_terminology_candidate_api_mismatch")
  }
  if (identical(candidate_sha,core_public_r4_terminology_candidate) &&
      (!"core_terminology_r4_spec" %in% getNamespaceExports("fhircore") ||
       !all(c("archive","systems","value_sets","version_bindings") %in%
         names(formals(fhircore::core_terminology_r4_spec)))))
    model_error("core_public_r4_terminology_candidate_api_mismatch")
  desc <- utils::packageDescription("fhircore")
  # Remote installation may record a git hash; if it does, check it.
  # Source installs do not attest git provenance; the caller must verify
  # checkout SHA before installation (CI does this explicitly).
  if (!is.null(desc$RemoteSha) && !identical(desc$RemoteSha, candidate_sha))
    model_error("core_candidate_hash_mismatch")
  invisible(TRUE)
}

#' List official observed resource names through the shared core candidate.
build_core_observed <- function(version, candidate_sha = NULL) {
  assert_core_provider(candidate_sha)
  fhircore::core_observed_model_catalog(version)
}

#' Open a shared candidate model handle from trusted local extracted files.
build_core_model <- function(directory, version, candidate_sha = NULL, max_cached = 8L,
                             expected_manifest = NULL) {
  assert_core_provider(candidate_sha)
  # Read candidate's single observed pin table; no copied fingerprints or
  # catalogue in fhirbuild. DSTU1 has only a legacy inventory, no model import.
  meta <- utils::read.csv(system.file("extdata", "model-observed-packages.csv",
    package = "fhircore", mustWork = TRUE), stringsAsFactors = FALSE)
  i <- match(version, meta$version)
  if (!is_scalar_text(version) || length(i) != 1L || is.na(i))
    model_error("unsupported_core_model_version")
  pin <- meta$manifest_fingerprint[[i]]
  if (!is_scalar_text(pin)||!grepl("^sha256:[a-f0-9]{64}$",pin))
    model_error("invalid_core_model_manifest_pin")
  if (!is.null(expected_manifest) &&
      (!is_scalar_text(expected_manifest)||!identical(expected_manifest,pin)))
    model_error("core_model_manifest_mismatch")
  handle <- fhircore::core_model_open(directory, version, pin,
                                      max_cached = max_cached)
  if (!identical(handle$version,version)||!identical(handle$manifest_fingerprint,pin))
    model_error("core_model_manifest_mismatch")
  structure(list(handle = handle, candidate_sha = candidate_sha,
                 provider_mode = if(is.null(candidate_sha)) "release" else "candidate",
                 provider_version = as.character(utils::packageVersion("fhircore")),
                 version = version, package = handle$package_id,
                 manifest_fingerprint = handle$manifest_fingerprint,
                 scope = "shared base schema metadata; not FHIR construction or validation"),
            class = "fhirbuild_core_model")
}

#' Retrieve shared core candidate catalog metadata.
build_core_catalog <- function(model) {
  if (!inherits(model, "fhirbuild_core_model")) model_error("invalid_core_model")
  assert_core_provider(model$candidate_sha)
  if (!inherits(model$handle,"fhircore_model_handle") ||
      !identical(model$version,model$handle$version) ||
      !identical(model$manifest_fingerprint,model$handle$manifest_fingerprint) ||
      !identical(model$package,model$handle$package_id)) model_error("invalid_core_model_identity")
  model$handle$catalog
}

#' Retrieve shared core candidate's base element metadata.
build_core_elements <- function(model, resource) {
  if (!inherits(model, "fhirbuild_core_model")) model_error("invalid_core_model")
  assert_core_provider(model$candidate_sha)
  if (!inherits(model$handle,"fhircore_model_handle") ||
      !identical(model$version,model$handle$version) ||
      !identical(model$manifest_fingerprint,model$handle$manifest_fingerprint) ||
      !identical(model$package,model$handle$package_id)) model_error("invalid_core_model_identity")
  result <- fhircore::core_model_elements(model$handle, resource, allow_abstract = FALSE)
  if (!identical(result$version,model$version)||
      !identical(result$manifest_fingerprint,model$manifest_fingerprint)||
      !identical(result$resource_type,resource)||
      !is.data.frame(result$elements)||
      !all(c("path","min","max","slice_name","choice","type_codes","type_details","target_profiles") %in%
           names(result$elements))) model_error("core_model_element_contract_mismatch")
  result
}
