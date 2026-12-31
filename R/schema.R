# Read all concrete base resource top-level field definitions from a verified
# local archive once. No row construction capability is implied.
schema_string <- function(x) if (is_scalar_text(x)) x else NA_character_

schema_field_rows <- function(snapshot, resource) {
  direct <- model_direct(snapshot, resource)
  result <- lapply(names(direct), function(field) {
    e <- direct[[field]]
    types <- model_types(e)
    raw_types <- vapply(e$type, function(x) schema_string(x$code), character(1))
    choice <- endsWith(field, "[x]")
    choices <- if (choice) paste0(sub("\\[x\\]$", "", field),
                                  vapply(types, model_choice_name, character(1)))
               else character()
    min <- suppressWarnings(as.integer(e$min))
    max <- schema_string(e$max)
    if (length(min) != 1L || is.na(min) || min < 0L ||
        is.na(max) || !grepl("^(\\*|[0-9]+)$", max) ||
        (max != "*" && min > as.integer(max)))
      model_error("model_cardinality")
    targets <- unique(unlist(lapply(e$type, function(x) x$targetProfile),
                             use.names = FALSE))
    profiles <- unique(unlist(lapply(e$type, function(x) x$profile),
                              use.names = FALSE))
    data.frame(
      resource_type = resource, field = field, path = e$path,
      min = min, max = max, required = min > 0L, choice = choice,
      raw_types = paste(raw_types, collapse = "|"),
      types = paste(types, collapse = "|"),
      choice_names = paste(choices, collapse = "|"),
      profiles = paste(profiles, collapse = "|"),
      target_profiles = paste(targets, collapse = "|"),
      content_reference = schema_string(e$contentReference),
      binding_strength = schema_string(e$binding$strength),
      binding_value_set = schema_string(e$binding$valueSet),
      is_modifier = isTRUE(e$isModifier), stringsAsFactors = FALSE)
  })
  do.call(rbind, result)
}

#' Discover exact base resource types and their top-level fields.
build_model_schema <- function(version, model_archive) {
  with_model_archive(model_archive, version,
    select = function(members) {
      # Only flat known StructureDefinition JSON filenames from exact locked
      # tarball. No profile archives or arbitrary extraction paths.
      m <- grep("^package/StructureDefinition-[A-Za-z0-9.-]+\\.json$",
                members, value = TRUE)
      if (!length(m) || length(m) > 10000L) model_error("model_members")
      m
    },
    read = function(folder, paths, lock) {
      rows <- list()
      fields <- list()
      for (path in paths) {
        d <- model_json(file.path(folder, path))
        # Ignore datatype/profile definitions; only canonical base resource
        # specializations identified by exact resource kind/type/canonical.
        if (!identical(d$resourceType, "StructureDefinition") ||
            !identical(d$kind, "resource") ||
            !(identical(d$derivation, "specialization") ||
              (identical(d$type, "Resource") && isTRUE(d$abstract) && is.null(d$derivation))) ||
            !is_scalar_text(d$type) ||
            !identical(d$url, paste0("http://hl7.org/fhir/StructureDefinition/", d$type)))
          next
        type <- d$type
        if (!identical(d$fhirVersion, version) ||
            !identical(path, model_name(type)) ||
            !is.logical(d$abstract) || length(d$abstract) != 1L || is.na(d$abstract) ||
            !is.list(d$snapshot$element) || !length(d$snapshot$element) ||
            type %in% names(rows))
          model_error("model_definition_mismatch")
        category <- if (d$abstract) "abstract" else if (type %in% c("Bundle", "Binary", "Parameters"))
          "special_payload" else "row_resource"
        if (!d$abstract)
          fields[[type]] <- schema_field_rows(d$snapshot$element, type)
        rows[[type]] <- data.frame(resource_type = type, abstract = d$abstract,
          category = category,
          top_level_field_count = if (d$abstract) NA_integer_ else nrow(fields[[type]]),
          construction_support = if (d$abstract) "not_applicable" else if (
            type %in% c("Patient", "Observation")) "limited_subset" else "not_implemented",
          stringsAsFactors = FALSE)
      }
      if (!length(rows)) model_error("model_catalog_empty")
      catalog <- do.call(rbind, unname(rows[sort(names(rows), method = "radix")]))
      row.names(catalog) <- NULL
      expected <- if (identical(version, "4.0.1")) 146L else 158L
      if (sum(!catalog$abstract) != expected ||
          sum(catalog$category == "special_payload") != 3L)
        model_error("model_catalog_count")
      fields <- fields[sort(names(fields), method = "radix")]
      structure(list(version = version, package = lock$package,
                     model_sha256 = lock$sha256, catalog = catalog,
                     fields = fields,
                     scope = "official top-level schema metadata; not full construction or validation"),
                class = "fhirbuild_model_schema")
    })
}

#' Query a concrete resource's official top-level metadata.
build_schema_fields <- function(schema, resource) {
  if (!inherits(schema, "fhirbuild_model_schema") ||
      !is_scalar_text(resource)) model_error("invalid_schema")
  if (!resource %in% schema$catalog$resource_type) model_error("unknown_resource")
  i <- match(resource, schema$catalog$resource_type)
  if (isTRUE(schema$catalog$abstract[[i]])) model_error("abstract_resource")
  schema$fields[[resource]]
}
