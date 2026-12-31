# Avoid a dependency on an unmerged branch. The seven types were published
# in fhirviews 0.5.1 before the upstream capability enumeration existed.
legacy_types <- c("Patient", "Observation", "Encounter", "Condition",
                  "Immunization", "Specimen", "DiagnosticReport")
unsupported_types <- c("Bundle", "Parameters", "Binary")

has_engine_api <- function(name) {
  name %in% getNamespaceExports("fhirviews")
}

engine_api <- function(name) {
  if (!has_engine_api(name)) {
    fail(paste0("Installed fhirviews lacks ", name,
                "(); install a version exposing the capability."),
         "fhirbuild_capability_error")
  }
  getExportedValue("fhirviews", name)
}

build_capabilities <- function() {
  # Use the English report when exposed, or the equivalent Spanish API if an
  # installation only exposes that one. Do not silently suppress report errors.
  if (has_engine_api("fhir_mapping_resources")) {
    report <- engine_api("fhir_mapping_resources")()
  } else if (has_engine_api("fhir_mapa_recursos")) {
    raw <- engine_api("fhir_mapa_recursos")()
    report <- data.frame(resource = raw$recurso,
                         level = ifelse(raw$nivel == "verificado",
                                        "verified", raw$nivel),
                         stringsAsFactors = FALSE)
  } else {
    report <- data.frame(resource = legacy_types, level = "legacy",
                         stringsAsFactors = FALSE)
  }
  if (!is.data.frame(report) || !all(c("resource", "level") %in% names(report)) ||
      !is.character(report$resource) || !is.character(report$level) ||
      !nrow(report) || anyNA(report$resource) || anyNA(report$level) ||
      any(!grepl("^[A-Z][A-Za-z0-9]+$", report$resource)) ||
      anyDuplicated(report$resource) || any(report$resource %in% unsupported_types) ||
      any(!report$level %in% c("legacy", "verified", "general"))) {
    fail("fhirviews returned an unsupported resource capability report.",
         "fhirbuild_capability_error")
  }
  out <- report[, c("resource", "level")]
  row.names(out) <- NULL
  out$engine_version <- as.character(utils::packageVersion("fhirviews"))
  out$metadata_api <- if (has_engine_api("fhir_mapping_resources")) {
    "fhir_mapping_resources"
  } else if (has_engine_api("fhir_mapa_recursos")) "fhir_mapa_recursos" else "legacy"
  out
}

assert_resource <- function(resource, capabilities = build_capabilities()) {
  if (!is_scalar_text(resource) || !resource %in% capabilities$resource) {
    fail(paste0("Resource type is not supported by the installed fhirviews ",
                "constructor; inspect build_capabilities()."),
         "fhirbuild_mapping_error")
  }
  invisible(resource)
}

# Expose the upstream schema report, binding lookup, and row diagnostics when
# present. Do not fabricate equivalent metadata on older engine versions.
build_fields <- function(resource, depth = 2, required = FALSE) {
  assert_resource(resource)
  engine_api("fhir_mapping_fields")(resource, depth = depth, required = required)
}

build_codes <- function(resource, field) {
  assert_resource(resource)
  engine_api("fhir_mapping_codes")(resource, field)
}

build_check <- function(data, mapping, max_errors = 100) {
  source <- build_source(data, mapping)
  engine_api("fhir_mapping_check")(source$data, source$mapping$engine,
                                    max_errors = max_errors)
}
