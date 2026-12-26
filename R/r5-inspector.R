# Opt-in all-type R5 structural inspection. A preview is not conformance.
# The only authority for schema metadata is the exact shared core model.
#
# This experiment deliberately accepts plain R lists, not JSON text. It
# therefore neither parses nor promises preservation of JSON number lexemes.
.r5_plain_object <- function(x) {
  is.list(x) && !is.object(x) && identical(names(attributes(x)), "names") &&
    length(x) >= 1L && length(x) <= 256L && !anyNA(names(x)) &&
    !anyDuplicated(names(x)) && all(nzchar(names(x))) && all(validUTF8(names(x))) &&
    all(nchar(names(x), type = "bytes") <= 128L)
}
.r5_plain_array <- function(x) {
  is.list(x) && !is.object(x) && is.null(attributes(x)) &&
    length(x) >= 1L && length(x) <= 100L
}
.r5_text <- function(x) {
  is.character(x) && is.null(attributes(x)) && length(x) == 1L &&
    !is.na(x) && isTRUE(validUTF8(x)) && nzchar(x) &&
    nchar(x, type = "bytes") <= 65536L && !grepl("[[:cntrl:]]", x)
}
.r5_date <- function(x) {
  .r5_text(x) && grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x) &&
    !startsWith(x, "0000") &&
    isTRUE(tryCatch(identical(format(as.Date(x, "%Y-%m-%d"), "%Y-%m-%d"), x),
                    error = function(e) FALSE))
}
.r5_instant <- function(x) {
  .r5_text(x) &&
    grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]Z$", x) &&
    .r5_date(substr(x, 1L, 10L))
}
.r5_number <- function(x, lower, upper) {
  typeof(x) %in% c("integer", "double") && !is.object(x) && is.null(attributes(x)) &&
    length(x) == 1L && is.finite(x) && !is.na(x) &&
    x == trunc(x) && x >= lower && x <= upper
}
.r5_primitive_types <- c("id", "string", "code", "markdown", "boolean",
  "uri", "url", "canonical", "integer", "positiveInt", "unsignedInt",
  "date", "dateTime", "instant", "time", "base64Binary", "oid", "uuid")

.r5_primitive <- function(x, type) {
  # Restrictive lexical subsets, not the full primitive grammars.
  switch(type,
    id = .r5_text(x) && grepl("^[A-Za-z0-9.-]{1,64}$", x),
    string = .r5_text(x), markdown = .r5_text(x),
    code = .r5_text(x) && !grepl("^ | $|  |[[:space:]]{2}", x),
    boolean = is.logical(x) && is.null(attributes(x)) &&
      length(x) == 1L && !is.na(x),
    uri = .r5_text(x) && grepl("^(https?://|urn:)[^[:space:]|]+$", x),
    url = .r5_text(x) && grepl("^https?://[^[:space:]|]+$", x),
    canonical = .r5_text(x) && grepl("^(https?://|urn:)[^[:space:]|]+$", x),
    integer = .r5_number(x, -2147483648, 2147483647),
    positiveInt = .r5_number(x, 1, 2147483647),
    unsignedInt = .r5_number(x, 0, 2147483647),
    date = .r5_date(x), dateTime = .r5_date(x) || .r5_instant(x),
    instant = .r5_instant(x),
    time = .r5_text(x) &&
      grepl("^([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]$", x),
    base64Binary = .r5_text(x) &&
      grepl("^(?:[A-Za-z0-9+/]{4})*(?:[A-Za-z0-9+/]{2}==|[A-Za-z0-9+/]{3}=)?$", x,
            perl = TRUE),
    oid = .r5_text(x) && grepl("^urn:oid:[0-2](\\.(0|[1-9][0-9]*))+$", x),
    uuid = .r5_text(x) &&
      grepl("^urn:uuid:[0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12}$", x),
    FALSE)
}

#' Inspect a plain synthetic R5 resource against a pinned local base snapshot.
#' No output unless explicit structural-only preview is requested and every
#' supplied supported field and required cardinality is checked.
build_r5_inspect <- function(model, resource, preview = FALSE, datatypes = FALSE,
                             advanced = FALSE, integer_decimal = FALSE) {
  if (!is.logical(advanced) || length(advanced) != 1L || is.na(advanced) ||
      !is.logical(integer_decimal) || length(integer_decimal) != 1L ||
      is.na(integer_decimal)) model_error("invalid_advanced_mode")
  if ((advanced && !isTRUE(datatypes)) || (integer_decimal && !isTRUE(advanced)))
    model_error("advanced_opt_in_required")
  if (!is.logical(datatypes) || length(datatypes) != 1L || is.na(datatypes))
    model_error("invalid_datatype_mode")
  if (!is.logical(preview) || length(preview) != 1L || is.na(preview))
    model_error("invalid_preview")
  if (!inherits(model, "fhirbuild_core_model") ||
      !identical(model$version, "5.0.0") ||
      !inherits(model$handle, "fhircore_model_handle") ||
      !identical(model$handle$version, "5.0.0") ||
      !identical(model$manifest_fingerprint, model$handle$manifest_fingerprint))
    model_error("unsupported_r5_model")
  # Reuse existing exact package/commit gates and the recorded model lock.
  assert_core_candidate(model$candidate_sha)
  if (datatypes && (!identical(model$candidate_sha, core_datatype_candidate) ||
      !all(c("core_model_datatypes", "core_model_datatype_elements") %in%
           getNamespaceExports("fhircore")))) model_error("core_datatype_pin_required")
  locks <- utils::read.csv(system.file("extdata", "model-observed-packages.csv",
    package = "fhircore", mustWork = TRUE), stringsAsFactors = FALSE)
  pin <- locks$manifest_fingerprint[locks$version == "5.0.0"]
  if (length(pin) != 1L || !identical(pin, model$manifest_fingerprint))
    model_error("r5_manifest_pin_required")
  catalog <- build_core_catalog(model)
  type <- NA_character_
  datatype_fingerprints <- stats::setNames(character(), character())
  registered <- c("Identifier", "HumanName", "Coding", "CodeableConcept",
                  "Quantity", "Reference", "Period", "Address", "Attachment")
  if (advanced) registered <- c(registered, "CodeableReference", "TriggerDefinition", "Money")
  datatype_catalog <- if (datatypes) fhircore::core_model_datatypes(model$handle) else NULL
  output <- function(status, code, path, checked, snapshot = NA_character_,
                     x = NULL, required_fields = character(), blocked_datatype = NA_character_) {
    list(version = "5.0.0", model_manifest = pin,
         resource_type = type,
         definition_fingerprint = snapshot,
         status = status, structural_checks_complete = identical(status, "supported_subset"),
         preview_requested = preview,
         datatype_mode = datatypes, advanced_mode = advanced,
         integer_decimal_mode = integer_decimal,
         datatype_fingerprints = datatype_fingerprints,
         scope = "R5 base structural subset only; not clinical or FHIR conformance",
         diagnostics = data.frame(path = path, code = code, status = status,
                                  datatype = blocked_datatype,
                                  stringsAsFactors = FALSE),
         checks = checked,
         required_root_fields = required_fields,
         conformance = c("FHIRPath_invariants_not_evaluated", "terminology_not_evaluated",
                          "profiles_not_evaluated", "semantic_constraints_not_evaluated",
                          "references_not_resolved", "wire_precision_not_evaluated"),
         resource = if (preview && identical(status, "supported_subset")) x else NULL)
  }
  checked <- 0L
  snapshot <- NA_character_
  required_fields <- character()
  reject <- function(status, code, path, blocked_datatype = NA_character_) {
    stop(structure(list(message = "R5 structural inspection did not produce a preview.",
      call = NULL, status = status, code = code, path = path,
      blocked_datatype = blocked_datatype),
      class = c("fhirbuild_r5_inspection_error", "error", "condition")))
  }
  if (!.r5_plain_object(resource) || !.r5_text(resource[["resourceType"]]))
    return(output("rejected", "plain_resource_object_required", "resource", checked))
  candidate <- resource[["resourceType"]]
  row <- match(candidate, catalog$resource_type)
  # Never reflect untrusted resource type or arbitrary unknown keys in diagnostics.
  if (is.na(row) || isTRUE(catalog$abstract[[row]]))
    return(output("rejected", "unknown_or_abstract_resource_type", "resourceType", checked))
  type <- catalog$resource_type[[row]]
  if (!.r5_text(resource[["id"]]) ||
      !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", resource[["id"]]))
    return(output("rejected", "synthetic_id_required", paste0(type, ".id"), checked))
  # No schema parser; use public core element metadata from the locked handle.
  info <- build_core_elements(model, type)
  if (!identical(info$version, "5.0.0") || !identical(info$resource_type, type) ||
      !identical(info$manifest_fingerprint, pin) || isTRUE(info$abstract))
    model_error("r5_definition_mismatch")
  snapshot <- info$fingerprint
  el <- info$elements
  nodes <- 0L
  text_bytes <- 0
  tick <- function(path, value, depth) {
    nodes <<- nodes + 1L
    if (nodes > 4096L || depth > 12L)
      reject("rejected", "structure_limit", path)
    if (is.character(value) && length(value) == 1L && !is.na(value)) {
      text_bytes <<- text_bytes + nchar(value, type = "bytes")
      if (text_bytes > 1048576)
        reject("rejected", "text_budget", path)
    }
  }
  direct <- function(schema, parent, diagnostic) {
    prefix <- paste0(parent, ".")
    d <- schema[startsWith(schema$path, prefix) &
              !grepl(".", substring(schema$path, nchar(prefix) + 1L), fixed=TRUE), , drop=FALSE]
    keys <- substring(d$path, nchar(prefix) + 1L)
    if (!length(keys) || anyDuplicated(keys) || any(!is.na(d$slice_name)))
      reject("unsupported", "ambiguous_snapshot_branch", diagnostic)
    list(rows = d, keys = keys)
  }
  # Complex datatype metadata comes exclusively from the shared candidate.
  datatype_schema <- function(name, diagnostic) {
    idx <- match(name, datatype_catalog$datatype)
    if (is.na(idx) || isTRUE(datatype_catalog$abstract[[idx]]) ||
        !identical(datatype_catalog$kind[[idx]], "complex-type"))
      reject("unsupported", "base_datatype_unavailable", diagnostic)
    dt <- fhircore::core_model_datatype_elements(model$handle, name)
    if (!identical(dt$version, "5.0.0") || !identical(dt$datatype, name) ||
        !identical(dt$kind, "complex-type") || !identical(dt$abstract, FALSE) ||
        !identical(dt$canonical, paste0("http://hl7.org/fhir/StructureDefinition/", name)) ||
        !identical(dt$manifest_fingerprint, pin) ||
        !identical(dt$fingerprint, datatype_catalog$fingerprint[[idx]]) ||
        !identical(dt$profile, "base_definition_only"))
      model_error("r5_datatype_definition_mismatch")
    datatype_fingerprints[[name]] <<- dt$fingerprint
    dt$elements
  }
  # Only narrow checked relative synthetic Reference form. No identity matching
  # or resolution, no profile guessing, no source-scope or server assertion.
  check_reference <- function(one, targets, diagnostic) {
    if (!.r5_plain_object(one))
      reject("rejected", "plain_object_required", diagnostic)
    ref <- one[["reference"]]
    if (!.r5_text(ref) ||
        !grepl("^[A-Z][A-Za-z0-9]*/DEMO-[A-Za-z0-9.-]{1,59}$", ref))
      reject("unsupported", "reference_form_not_supported", diagnostic)
    if ("identifier" %in% names(one))
      reject("unsupported", "reference_identifier_not_evaluated", diagnostic)
    target <- sub("/.*$", "", ref)
    concrete <- catalog$resource_type[!catalog$abstract]
    base <- "http://hl7.org/fhir/StructureDefinition/"
    if (!target %in% concrete)
      reject("rejected", "reference_target_mismatch", diagnostic)
    if (!length(targets) || anyNA(targets) || any(!startsWith(targets, base)))
      reject("unsupported", "reference_target_profile_not_evaluated", diagnostic)
    allowed <- substring(targets, nchar(base) + 1L)
    # Do not infer ancestry for abstract DomainResource or a custom profile.
    if (any(!allowed %in% c(concrete, "Resource")))
      reject("unsupported", "reference_target_profile_not_evaluated", diagnostic)
    if (!target %in% allowed && !"Resource" %in% allowed)
      reject("rejected", "reference_target_mismatch", diagnostic)
    if ("type" %in% names(one)) {
      declared <- one[["type"]]
      if (!.r5_text(declared) || !declared %in% c(target, paste0(base,target)))
        reject("rejected", "reference_type_mismatch", diagnostic)
    }
    invisible(TRUE)
  }
  # Exact integer-valued synthetic decimals, not arbitrary FHIR decimal
  # lexemes. A pre-parsed R double or character string is never accepted.
  exact_decimal <- function(x) {
    is.integer(x) && is.null(attributes(x)) && length(x) == 1L &&
      !is.na(x) && x >= 0L
  }
  check_advanced <- function(one, chosen, diagnostic) {
    if (!.r5_plain_object(one))
      reject("rejected", "plain_object_required", diagnostic, chosen)
    if (identical(chosen, "CodeableReference")) {
      # Both variants could be semantically equivalent or contradictory. There
      # is no equivalence engine; the narrow subset requires exactly one.
      members <- intersect(names(one), c("concept","reference"))
      if (length(members) != 1L)
        reject("unsupported", "codeable_reference_exclusive_member_required",
               diagnostic, chosen)
    }
    if (identical(chosen, "TriggerDefinition")) {
      if (!.r5_text(one[["type"]]) ||
          !identical(one[["type"]], "named-event") ||
          !.r5_text(one[["name"]]) ||
          !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", one[["name"]]))
        reject("unsupported", "synthetic_named_trigger_only", diagnostic, chosen)
    }
    if (identical(chosen, "Money")) {
      if (!integer_decimal)
        reject("unsupported", "integer_decimal_opt_in_required", diagnostic, chosen)
      if (!exact_decimal(one[["value"]]))
        reject("unsupported", "exact_nonnegative_r_integer_required", diagnostic, chosen)
      if (!.r5_text(one[["currency"]]) ||
          !grepl("^[A-Z]{3}$", one[["currency"]]))
        reject("rejected", "currency_lexical_subset_required", diagnostic, chosen)
    }
    invisible(TRUE)
  }
  walk <- function(obj, schema, parent, diagnostic, depth, datatype = NULL,
                   outer_targets = character()) {
    tick(diagnostic, obj, depth)
    if (!.r5_plain_object(obj)) reject("rejected", "plain_object_required", diagnostic)
    d <- direct(schema, parent, diagnostic)$rows
    keys <- substring(d$path, nchar(parent) + 2L)
    if (identical(diagnostic, type)) required_fields <<- keys[d$min > 0L]
    counts <- integer(nrow(d))
    for (key in names(obj)) {
      # Primitive extension siblings and dynamic datatype/contained content are
      # unsupported, not silently stripped or treated as ordinary primitives.
      if (startsWith(key, "_") || key %in% c("extension", "modifierExtension", "contained", "implicitRules"))
        reject("unsupported", "extensions_contained_or_rules_not_evaluated", diagnostic)
      ix <- integer()
      chosen <- character()
      for (i in which(!d$choice & keys == key)) {
        ix <- c(ix, i)
        ts <- model_types(list(type = d$type_details[[i]]))
        chosen <- c(chosen, if (length(ts) == 1L) ts else NA_character_)
      }
      for (i in which(d$choice)) {
        ts <- model_types(list(type = d$type_details[[i]]))
        opts <- paste0(sub("\\[x\\]$", "", keys[[i]]),
                       vapply(ts, model_choice_name, character(1)))
        j <- which(opts == key)
        if (length(j)) {
          ix <- c(ix, rep(i, length(j)))
          chosen <- c(chosen, ts[j])
        }
      }
      if (!length(ix)) reject("rejected", "unknown_element", diagnostic)
      if (length(ix) != 1L || length(chosen) != 1L)
        reject("unsupported", "ambiguous_wire_name", diagnostic)
      i <- ix[[1L]]
      path <- paste0(diagnostic, ".", keys[[i]])
      schema_path <- d$path[[i]]
      if (identical(datatype, "Attachment") && !key %in%
          c("id","contentType","language","title","creation"))
        reject("unsupported", "attachment_payload_not_evaluated", path)
      if (identical(datatype, "Quantity") &&
          !key %in% c("id","unit","system","code",
                     if (integer_decimal) "value" else character()))
        reject("unsupported", "quantity_precision_not_evaluated", path, datatype)
      if (identical(datatype, "Money") && !key %in% c("id","value","currency"))
        reject("unsupported", "money_field_not_evaluated", path, datatype)
      if (identical(datatype, "TriggerDefinition") &&
          !key %in% c("id","type","name"))
        reject("unsupported", "trigger_payload_not_evaluated", path, datatype)
      if (d$max[[i]] == "0") reject("rejected", "forbidden_element", path)
      # Reject unresolved reuse/contentReference and type profiles. Core retains
      # them rather than materializing a schema or interpreting a profile.
      if (is.na(chosen) || !is.na(d$content_reference[[i]]) ||
          !is.na(d$legacy_name_reference[[i]]))
        reject("unsupported", "unresolved_type_or_content_reference", path)
      ts <- model_types(list(type = d$type_details[[i]]))
      j <- match(chosen, ts)
      if (is.na(j) || length(d$type_profiles[[i]][[j]]) > 0L)
        reject("unsupported", "type_profile_not_evaluated", path)
      if (counts[[i]] > 0L)
        reject(if (d$max[[i]] == "1") "rejected" else "unsupported",
               "multiple_choice_alternatives", path)
      value <- obj[[key]]
      if (d$max[[i]] == "1") values <- list(value) else {
        if (!.r5_plain_array(value))
          reject("rejected", "nonempty_plain_array_required", path)
        values <- value
      }
      counts[[i]] <- length(values)
      if (d$max[[i]] != "*" && counts[[i]] > as.numeric(d$max[[i]]))
        reject("rejected", "maximum_cardinality", path)
      for (one in values) {
        tick(path, one, depth + 1L)
        if (identical(chosen, "BackboneElement")) {
          walk(one, schema, schema_path, path, depth + 1L)
        } else if (chosen %in% .r5_primitive_types) {
          # A Reference.type short relative URI was already checked against
          # the exact reference target; preserve it unchanged.
          if (!(identical(datatype, "Reference") && key == "type" && chosen == "uri") &&
              !isTRUE(.r5_primitive(one, chosen)))
            reject("rejected", "primitive_subset_mismatch", path)
        } else if (identical(chosen, "decimal") && key == "value" &&
                   integer_decimal && isTRUE(datatype %in% c("Money","Quantity"))) {
          if (!exact_decimal(one))
            reject("unsupported", "exact_nonnegative_r_integer_required", path, datatype)
        } else if (datatypes && chosen %in% registered) {
          if (identical(chosen, "Reference")) {
            # CodeableReference field-level targetProfile applies to its
            # reference member. Both outer and inner admissibility must hold.
            if (identical(datatype, "CodeableReference")) {
              check_reference(one, outer_targets, path)
              inner <- d$target_profiles[[i]][[j]]
              if (length(inner)) check_reference(one, inner, path)
            } else check_reference(one, d$target_profiles[[i]][[j]], path)
          }
          if (advanced && chosen %in% c("CodeableReference","TriggerDefinition","Money"))
            check_advanced(one, chosen, path)
          nested <- datatype_schema(chosen, path)
          walk(one, nested, chosen, path, depth + 1L, datatype = chosen,
               outer_targets = if (identical(chosen,"CodeableReference"))
                 d$target_profiles[[i]][[j]] else character())
        } else {
          reject("unsupported", "complex_or_precision_sensitive_datatype", path, chosen)
        }
        checked <<- checked + 1L
      }
    }
    missing <- which(counts < d$min)
    if (length(missing)) reject("rejected", "minimum_cardinality",
      paste0(diagnostic, ".", keys[[missing[[1L]]]]))
    invisible(TRUE)
  }
  tryCatch({
    walk(resource[setdiff(names(resource), "resourceType")], el, type, type, 0L)
    output("supported_subset", "structural_subset_checked", type, checked,
           snapshot, resource, required_fields)
  }, fhirbuild_r5_inspection_error = function(e)
    output(e$status, e$code, e$path, checked, snapshot,
           required_fields = required_fields, blocked_datatype = e$blocked_datatype))
}
