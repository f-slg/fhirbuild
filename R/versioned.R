# Experimental construction using exact local official base model archives.
# Only a deliberately small field/type adapter matrix; not a FHIR validator.
model_locks <- list(
  "4.0.1" = list(package = "hl7.fhir.r4.core",
    sha256 = "b090bf929e1f665cf2c91583720849695bc38d2892a7c5037c56cb00817fb091"),
  "5.0.0" = list(package = "hl7.fhir.r5.core",
    sha256 = "74b27cd1bfce9e80eaceac431edf230b0945a443564fbf5512f82e5fa50a80d4")
)

model_error <- function(code, field = NULL) {
  fail("Versioned construction rejected the input or model contract.",
       "fhirbuild_model_error", code = code, field = field)
}

model_json <- function(path) {
  tryCatch(jsonlite::fromJSON(path, simplifyVector = FALSE),
           error = function(e) model_error("invalid_model_json"))
}

model_name <- function(resource) {
  paste0("package/StructureDefinition-", resource, ".json")
}

with_model_archive <- function(archive, version, select, read) {
  if (!is_scalar_text(version) || !version %in% names(model_locks))
    model_error("unsupported_version")
  lock <- model_locks[[version]]
  if (!requireNamespace("digest", quietly = TRUE)) model_error("optional_dependency_unavailable")
  if (!is_scalar_text(archive) || !file.exists(archive) || dir.exists(archive))
    model_error("model_unavailable")
  size <- file.info(archive)$size
  if (is.na(size) || size <= 0 || size > 100 * 1024^2) model_error("model_size")
  # Copy the candidate to a private dir and hash the exact copy before use;
  # prevents a caller swapping files between verification and decompression.
  folder <- tempfile("fhirbuild-model-")
  if (!dir.create(folder, mode = "0700")) model_error("local_io")
  on.exit(unlink(folder, recursive = TRUE), add = TRUE)
  staged <- file.path(folder, "model.tgz")
  if (!file.copy(archive, staged, overwrite = FALSE)) model_error("local_io")
  if (!identical(digest::digest(staged, algo = "sha256", file = TRUE), lock$sha256))
    model_error("model_hash_mismatch")
  # Only the locked exact official byte archive is decompressed; extract
  # specific known members into the private directory, not arbitrary paths.
  members <- tryCatch(utils::untar(staged, list = TRUE, tar = "internal"),
                      error = function(e) model_error("model_archive"))
  names <- c("package/package.json", select(members))
  if (anyDuplicated(names) || any(vapply(names, function(n) sum(members == n) != 1L, logical(1))))
    model_error("model_members")
  status <- tryCatch(utils::untar(staged, files = names, exdir = folder, tar = "internal"),
                     error = function(e) model_error("model_archive"))
  if (!is.null(status) && !identical(as.integer(status), 0L))
    model_error("model_archive")
  pkg <- model_json(file.path(folder, names[[1L]]))
  if (!identical(pkg$name, lock$package) || !identical(pkg$version, version))
    model_error("model_version_mismatch")
  read(folder, names[-1L], lock)
}

model_snapshot <- function(archive, resource, version) {
  with_model_archive(archive, version,
    select = function(members) c(model_name(resource), model_name("CodeableConcept")),
    read = function(folder, names, lock) {
  read_sd <- function(path, type) {
    d <- model_json(file.path(folder, path))
    if (!identical(d$resourceType, "StructureDefinition") ||
        !identical(d$url, paste0("http://hl7.org/fhir/StructureDefinition/", type)) ||
        !identical(d$fhirVersion, version) || !identical(d$type, type) ||
        !identical(d$derivation, "specialization") || !is.list(d$snapshot$element) ||
        !length(d$snapshot$element))
      model_error("model_definition_mismatch")
    # Base resource snapshots only; no arbitrary profile assumptions.
    d$snapshot$element
  }
  list(resource = read_sd(names[[1L]], resource),
       codeable = read_sd(names[[2L]], "CodeableConcept"),
       package = lock$package, sha256 = lock$sha256)
    })
}

model_direct <- function(snapshot, root) {
  # Exactly immediate top-level properties, including inherited elements.
  prefix <- paste0(root, ".")
  matches <- Filter(function(e) is_scalar_text(e$path) && startsWith(e$path, prefix) &&
    !grepl(".", substring(e$path, nchar(prefix) + 1L), fixed = TRUE), snapshot)
  keys <- vapply(matches, function(e) substring(e$path, nchar(prefix) + 1L), character(1))
  if (!length(keys) || anyDuplicated(keys)) model_error("model_path_ambiguity")
  stats::setNames(matches, keys)
}

model_types <- function(e) {
  vapply(e$type, function(t) {
    code <- t$code
    # FHIR primitive definitions can expose FHIRPath System.* with explicit
    # FHIR type extension; use that extension rather than guessing.
    if (is_scalar_text(code) && startsWith(code, "http://hl7.org/fhirpath/System.")) {
      for (x in t$extension) {
        if (identical(x$url, "http://hl7.org/fhir/StructureDefinition/structuredefinition-fhir-type")) {
          code <- x$valueUrl
          if (is.null(code)) code <- x$valueCode
        }
      }
    }
    if (!is_scalar_text(code)) model_error("model_type_mismatch")
    code
  }, character(1))
}

model_choice_name <- function(type) paste0(toupper(substr(type, 1L, 1L)), substring(type, 2L))

model_field <- function(fields, key) {
  if (key %in% names(fields) && !endsWith(key, "[x]")) {
    t <- model_types(fields[[key]])
    if (length(t) != 1L) model_error("unsupported_type", key)
    return(list(path = key, type = t[[1L]]))
  }
  for (n in names(fields)[endsWith(names(fields), "[x]")]) {
    stem <- sub("\\[x\\]$", "", n)
    types <- model_types(fields[[n]])
    m <- which(paste0(stem, vapply(types, model_choice_name, character(1))) == key)
    if (length(m) == 1L) return(list(path = n, type = types[[m]]))
  }
  model_error("unknown_element", key)
}

model_value <- function(value, type, field, codeable) {
  # A tiny, explicit adapter registry. Never treat an arbitrary R list as a
  # validated complex FHIR datatype. Text-only CodeableConcept verified against
  # that same release's local definition. Required terminology binding and
  # FHIRPath constraints are not evaluated.
  scalar <- function() is_scalar_text(value) && !grepl("[[:cntrl:]]", value)
  good <- switch(type,
    id = scalar() && grepl("^[A-Za-z0-9.-]{1,64}$", value),
    string = scalar(),
    code = scalar() && !grepl("^ | $|  |[\r\n\t]", value),
    boolean = is.logical(value) && length(value) == 1L && !is.na(value),
    integer = is.integer(value) && length(value) == 1L && !is.na(value),
    date = scalar() && grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", value) &&
      isTRUE(tryCatch(identical(format(as.Date(value, format = "%Y-%m-%d"), "%Y-%m-%d"),
                               value), error = function(e) FALSE)),
    CodeableConcept = {
      d <- model_direct(codeable, "CodeableConcept")
      is.list(value) && identical(names(value), "text") &&
        is_scalar_text(value$text) && !grepl("[[:cntrl:]]", value$text) &&
        all(vapply(d, function(e) identical(as.integer(e$min), 0L), logical(1))) &&
        "text" %in% names(d) && identical(model_types(d$text), "string") &&
        identical(d$text$max, "1")
    },
    model_error("unsupported_type", field))
  if (!isTRUE(good)) model_error("invalid_value", field)
  invisible(value)
}

#' Build a limited versioned synthetic resource from exact local model package.
build_versioned <- function(resource, fields, version, model_archive) {
  if (!is_scalar_text(version) || !version %in% names(model_locks))
    model_error("unsupported_version")
  if (!is_scalar_text(resource) || !resource %in% c("Patient", "Observation"))
    model_error("unsupported_resource")
  if (!is.list(fields) || !is_named_unique(fields) || length(fields) > 64L)
    model_error("invalid_fields")
  sd <- model_snapshot(model_archive, resource, version)
  available <- model_direct(sd$resource, resource)
  # Explicit synthetic logical id contract; no generated IDs or hidden data.
  if (!is_scalar_text(fields$id) || !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", fields$id))
    model_error("synthetic_scope", "id")
  counts <- stats::setNames(integer(length(available)), names(available))
  result <- list(resourceType = resource)
  for (key in names(fields)) {
    info <- model_field(available, key)
    def <- available[[info$path]]
    value <- fields[[key]]
    if (identical(def$max, "0")) model_error("cardinality", key)
    if (identical(def$max, "1")) {
      model_value(value, info$type, key, sd$codeable)
      n <- 1L
    } else {
      # Repeating fields must be explicit nonempty unnamed lists.
      if (!is.list(value) || !is.null(names(value)) || !length(value) || length(value)>100L)
        model_error("cardinality", key)
      for (item in value) model_value(item, info$type, key, sd$codeable)
      n <- length(value)
    }
    counts[[info$path]] <- counts[[info$path]] + n
    result[[key]] <- value
  }
  for (path in names(available)) {
    def <- available[[path]]
    if (counts[[path]] < as.integer(def$min) ||
        (!identical(def$max, "*") && counts[[path]] > as.integer(def$max)))
      model_error("cardinality", path)
  }
  list(version = version, package = sd$package, model_sha256 = sd$sha256,
       scope = "top-level structural subset only; not FHIR validation",
       resource = result)
}
