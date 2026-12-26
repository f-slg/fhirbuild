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
  .inspect_release_structure(model, resource, preview, datatypes, advanced,
                             integer_decimal, generic = FALSE)
}

#' Exact modern-release structural inspection using a separately verified core pin.
build_release_inspect <- function(model, resource, preview = FALSE, datatypes = FALSE,
                                  advanced = FALSE, integer_decimal = FALSE) {
  .inspect_release_structure(model, resource, preview, datatypes, advanced,
                             integer_decimal, generic = TRUE)
}

.inspect_release_structure <- function(model, resource, preview, datatypes,
                                       advanced, integer_decimal, generic) {
  if (!is.logical(advanced) || length(advanced) != 1L || is.na(advanced) ||
      !is.logical(integer_decimal) || length(integer_decimal) != 1L ||
      is.na(integer_decimal)) model_error("invalid_advanced_mode")
  if ((advanced && !isTRUE(datatypes)) || (integer_decimal && !isTRUE(advanced)))
    model_error("advanced_opt_in_required")
  if (!is.logical(datatypes) || length(datatypes) != 1L || is.na(datatypes))
    model_error("invalid_datatype_mode")
  if (!is.logical(preview) || length(preview) != 1L || is.na(preview))
    model_error("invalid_preview")
  modern <- c("1.0.2","3.0.2","4.0.1","4.3.0","5.0.0","6.0.0-snapshot1")
  model_error_code <- if (generic) "unsupported_modern_model" else "unsupported_r5_model"
  if (!inherits(model, "fhirbuild_core_model") ||
      !is_scalar_text(model$version) || !model$version %in% modern ||
      (!generic && !identical(model$version, "5.0.0")) ||
      !inherits(model$handle, "fhircore_model_handle") ||
      !identical(model$handle$version, model$version) ||
      !identical(model$manifest_fingerprint, model$handle$manifest_fingerprint))
    model_error(model_error_code)
  version <- model$version
  historical <- version %in% c("1.0.2","3.0.2")
  # Reuse existing exact package/commit gates and the recorded model lock.
  assert_core_candidate(model$candidate_sha)
  if (generic && !identical(model$candidate_sha, core_multirelease_candidate))
    model_error("core_multirelease_pin_required")
  if (datatypes && (!model$candidate_sha %in% c(core_datatype_candidate,core_multirelease_candidate) ||
      !all(c("core_model_datatypes", "core_model_datatype_elements") %in%
           getNamespaceExports("fhircore")))) model_error("core_datatype_pin_required")
  locks <- utils::read.csv(system.file("extdata", "model-observed-packages.csv",
    package = "fhircore", mustWork = TRUE), stringsAsFactors = FALSE)
  pin <- locks$manifest_fingerprint[locks$version == version]
  if (length(pin) != 1L || !identical(pin, model$manifest_fingerprint))
    model_error(if (generic) "modern_manifest_pin_required" else "r5_manifest_pin_required")
  catalog <- build_core_catalog(model)
  type <- NA_character_
  datatype_fingerprints <- stats::setNames(character(), character())
  historical_profile_fingerprints <- stats::setNames(character(), character())
  registered <- c("Identifier", "HumanName", "Coding", "CodeableConcept",
                  "Quantity", "Reference", "Period", "Address", "Attachment")
  if (advanced) {
    if (generic && historical) registered <- c(registered,"ElementDefinition")
    if (version %in% c("4.3.0","5.0.0","6.0.0-snapshot1"))
      registered <- c(registered,"CodeableReference")
    if (version != "1.0.2") registered <- c(registered,"TriggerDefinition")
    if (version %in% c("4.0.1","4.3.0","5.0.0","6.0.0-snapshot1"))
      registered <- c(registered,"Money")
  }
  trigger_name <- if (identical(version,"3.0.2")) "eventName" else "name"
  datatype_catalog <- if (datatypes) fhircore::core_model_datatypes(model$handle) else NULL
  output <- function(status, code, path, checked, snapshot = NA_character_,
                     x = NULL, required_fields = character(), blocked_datatype = NA_character_) {
    result <- list(version = version, model_manifest = pin,
         resource_type = type,
         definition_fingerprint = snapshot,
         status = status, structural_checks_complete = identical(status, "supported_subset"),
         preview_requested = preview,
         datatype_mode = datatypes, advanced_mode = advanced,
         integer_decimal_mode = integer_decimal,
         datatype_fingerprints = datatype_fingerprints,
         historical_profile_fingerprints = historical_profile_fingerprints,
         scope = if (generic) paste(version,"base structural subset only; not clinical or FHIR conformance") else
           "R5 base structural subset only; not clinical or FHIR conformance",
         diagnostics = data.frame(path = path, code = code, status = status,
                                  datatype = blocked_datatype,
                                  stringsAsFactors = FALSE),
         checks = checked,
         required_root_fields = required_fields,
         conformance = c("FHIRPath_invariants_not_evaluated", "terminology_not_evaluated",
                          "profiles_not_evaluated", "semantic_constraints_not_evaluated",
                          "references_not_resolved", "wire_precision_not_evaluated"),
         resource = if (preview && identical(status, "supported_subset")) x else NULL)
    if (generic) result$release_stability <- if (identical(version,"6.0.0-snapshot1"))
      "experimental_exact_snapshot" else "exact_published_edition"
    result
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
  if (!identical(info$version, version) || !identical(info$resource_type, type) ||
      !identical(info$manifest_fingerprint, pin) || isTRUE(info$abstract))
    model_error(if (generic) "modern_definition_mismatch" else "r5_definition_mismatch")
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
    if (!identical(dt$version, version) || !identical(dt$datatype, name) ||
        !identical(dt$kind, "complex-type") || !identical(dt$abstract, FALSE) ||
        !identical(dt$canonical, paste0("http://hl7.org/fhir/StructureDefinition/", name)) ||
        !identical(dt$manifest_fingerprint, pin) ||
        !identical(dt$fingerprint, datatype_catalog$fingerprint[[idx]]) ||
        !identical(dt$profile, "base_definition_only"))
      model_error(if (generic) "modern_datatype_definition_mismatch" else "r5_datatype_definition_mismatch")
    if (generic && !identical(dt$classification,datatype_catalog$classification[[idx]]))
      model_error("modern_datatype_classification_mismatch")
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
          !.r5_text(one[[trigger_name]]) ||
          !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", one[[trigger_name]]))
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
  # DSTU2 Money is a constrained Quantity, not a modern Money datatype.
  # This single explicit profile rule is grounded in the exact official
  # Money profile observed in the imported package. Re-fingerprint through
  # the shared core's bounded manifest reader before evaluating it. No
  # arbitrary profile fallback, and no decimal lexical precision promise.
  check_legacy_money <- function(one, diagnostic) {
    if (!advanced || !integer_decimal)
      reject("unsupported","legacy_money_exact_integer_opt_in_required",diagnostic,"Quantity")
    if (!length(historical_profile_fingerprints)) {
      profile <- "sha256:a779716fd02cf4a1e1ccabcac4b97eeebebafd3dc7d6ed40c72d712baa86e40c"
      manifest <- fhircore::core_model_manifest(model$handle$directory)
      i <- match("StructureDefinition-Money.json",manifest$files$file)
      if (!identical(manifest$fingerprint,pin) || is.na(i) ||
          !identical(manifest$files$fingerprint[[i]],profile))
        model_error("legacy_money_profile_pin_mismatch")
      historical_profile_fingerprints[["DSTU2-Money"]] <<- profile
    }
    # Exact nonnegative R integer + selected synthetic ISO currency subset.
    # Satisfies the explicit mny-1 and qty-3 conditions for this subset.
    # No arbitrary currency terminology validation and no unit/comparator.
    if (!.r5_plain_object(one) || any(!names(one) %in% c("value","system","code")) ||
        !exact_decimal(one[["value"]]) ||
        !identical(one[["system"]],"urn:iso:std:iso:4217") ||
        !identical(one[["code"]],"USD"))
      reject("unsupported","legacy_money_usd_integer_subset_required",diagnostic,"Quantity")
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
      # Legacy snapshots may expose repeated Reference alternatives with
      # release-specific target metadata; all other ambiguous options fail.
      # Unresolved/missing type codes remain unsupported, never guessed.
      codes <- function(row) {
        if (!generic) return(model_types(list(type=d$type_details[[row]])))
        vapply(d$type_details[[row]],function(t) {
          tryCatch(model_types(list(type=list(t)))[[1L]],
                   fhirbuild_model_error=function(e) NA_character_)
        }, character(1))
      }
      candidates <- list()
      for (i in which(!d$choice & keys == key)) {
        ts <- codes(i)
        if (length(ts)==1L) candidates[[length(candidates)+1L]] <-
          list(i=i,chosen=ts[[1L]],selected=1L)
        else if (generic && historical && length(ts)>1L &&
                 !anyNA(ts) && all(ts=="Reference"))
          candidates[[length(candidates)+1L]] <-
            list(i=i,chosen="Reference",selected=seq_along(ts))
        else candidates[[length(candidates)+1L]] <-
          list(i=i,chosen=NA_character_,selected=integer())
      }
      for (i in which(d$choice)) {
        ts <- codes(i)
        stem <- sub("\\[x\\]$", "", keys[[i]])
        if (anyNA(ts) && startsWith(key,stem))
          reject("unsupported","unresolved_choice_type",paste0(diagnostic,".",keys[[i]]))
        opts <- paste0(stem,vapply(ts[!is.na(ts)],model_choice_name,character(1)))
        select <- which(!is.na(ts))[which(opts==key)]
        if (length(select)==1L) candidates[[length(candidates)+1L]] <-
          list(i=i,chosen=ts[[select]],selected=select)
        else if (length(select)>1L && generic && historical && all(ts[select]=="Reference"))
          candidates[[length(candidates)+1L]] <-
            list(i=i,chosen="Reference",selected=select)
        else if (length(select)>1L)
          reject("unsupported","ambiguous_wire_name",diagnostic)
      }
      if (!length(candidates)) reject("rejected","unknown_element",diagnostic)
      if (length(candidates)!=1L) reject("unsupported","ambiguous_wire_name",diagnostic)
      chosen <- candidates[[1L]]$chosen
      i <- candidates[[1L]]$i
      selected <- candidates[[1L]]$selected
      path <- paste0(diagnostic, ".", keys[[i]])
      schema_path <- d$path[[i]]
      if (identical(datatype,"ElementDefinition") &&
          (!generic || !historical || !identical(key,"path")))
        reject("unsupported","historical_element_definition_path_only",path,datatype)
      if (identical(datatype,"ElementDefinition") &&
          (!.r5_text(obj[[key]]) ||
           !grepl("^[A-Z][A-Za-z0-9]{0,63}([.][a-z][A-Za-z0-9]{0,63}){0,7}$",obj[[key]])))
        reject("unsupported","historical_element_definition_path_subset",path,datatype)
      if (identical(datatype, "Attachment") && !key %in%
          c("id","contentType","language","title","creation"))
        reject("unsupported", "attachment_payload_not_evaluated", path, datatype)
      if (identical(datatype, "Quantity") &&
          !key %in% c("id","unit","system","code",
                     if (integer_decimal) "value" else character()))
        reject("unsupported", "quantity_precision_not_evaluated", path, datatype)
      if (identical(datatype, "Money") && !key %in% c("id","value","currency"))
        reject("unsupported", "money_field_not_evaluated", path, datatype)
      if (identical(datatype, "TriggerDefinition") &&
          !key %in% c("id","type",trigger_name))
        reject("unsupported", "trigger_payload_not_evaluated", path, datatype)
      if (d$max[[i]]=="0") reject("rejected","forbidden_element",path)
      if (is.na(chosen) || !length(selected) || !is.na(d$content_reference[[i]]) ||
          !is.na(d$legacy_name_reference[[i]]))
        reject("unsupported","unresolved_type_or_content_reference",path,chosen)
      profiles <- d$type_profiles[[i]][selected]
      targets_by_entry <- d$target_profiles[[i]][selected]
      selected_details <- d$type_details[[i]][selected]
      # Preserve the older R5 logic exactly. In the new other-release lane,
      # aggregation/versioning constraints are not interpreted.
      if (generic && version!="5.0.0" &&
          any(vapply(selected_details,function(z)
            length(z$aggregation)>0L || length(z$versioning)>0L,logical(1))))
        reject("unsupported","type_aggregation_or_versioning_not_evaluated",path,chosen)
      legacy_money <- generic && identical(version,"1.0.2") &&
        identical(type,"PaymentReconciliation") && identical(schema_path,"PaymentReconciliation.total") &&
        identical(chosen,"Quantity") && length(selected)==1L &&
        identical(unlist(profiles,use.names=FALSE),"http://hl7.org/fhir/StructureDefinition/Money") &&
        !any(lengths(targets_by_entry)>0L)
      legacy_linkage <- generic && identical(version,"3.0.2") &&
        identical(type,"Linkage") && identical(schema_path,"Linkage.item.resource") &&
        identical(chosen,"Reference") && length(selected)==1L &&
        !any(lengths(profiles)>0L) && !any(lengths(targets_by_entry)>0L)
      if (legacy_money) {
        targets <- character()
      } else if (legacy_linkage) {
        # Exact STU3 Linkage.item.resource declares an unqualified Reference.
        # Permit only known concrete local synthetic reference syntax; no
        # resource equality/identity inference and no other untyped fields.
        targets <- "http://hl7.org/fhir/StructureDefinition/Resource"
      } else if (generic && identical(version,"1.0.2") && identical(chosen,"Reference")) {
        # DSTU2 type.profile refers to allowed target. Every individual
        # profile vector must contain exactly one base target. Multiple
        # profiles within one entry are conjunctive, not a simple union.
        if (any(lengths(profiles)!=1L) || any(lengths(targets_by_entry)>0L))
          reject("unsupported","legacy_reference_profile_not_evaluated",path,chosen)
        targets <- unlist(profiles,use.names=FALSE)
      } else {
        if (any(lengths(profiles)>0L))
          reject("unsupported","type_profile_not_evaluated",path,chosen)
        if (length(selected)>1L && any(lengths(targets_by_entry)!=1L))
          reject("unsupported","historical_reference_alternatives_not_evaluated",path,chosen)
        targets <- unlist(targets_by_entry,use.names=FALSE)
      }
      if (is.null(targets)) targets <- character()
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
          if (legacy_money) check_legacy_money(one,path)
          if (identical(chosen,"ElementDefinition") &&
              (!generic || !historical || !advanced || !identical(type,"DataElement") ||
               !identical(schema_path,"DataElement.element")))
            reject("unsupported","historical_element_definition_scope",path,chosen)
          if (identical(chosen, "Reference")) {
            # CodeableReference field-level targetProfile applies to its
            # reference member. Both outer and inner admissibility must hold.
            if (identical(datatype, "CodeableReference")) {
              check_reference(one, outer_targets, path)
              inner <- targets
              if (length(inner)) check_reference(one, inner, path)
            } else check_reference(one, targets, path)
          }
          if (advanced && chosen %in% c("CodeableReference","TriggerDefinition","Money"))
            check_advanced(one, chosen, path)
          nested <- datatype_schema(chosen, path)
          walk(one, nested, chosen, path, depth + 1L, datatype = chosen,
               outer_targets = if (identical(chosen,"CodeableReference"))
                 targets else character())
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
    if (generic && identical(version,"3.0.2") && identical(type,"Linkage")) {
      # Explicit single invariant/cardinality supplement and selected syntax
      # for this historical fixture only; no inferred identities or linkage.
      items <- resource[["item"]]
      if (length(items)<2L) reject("rejected","legacy_linkage_two_items_required","Linkage.item")
      roles <- vapply(items,function(x) x[["type"]],character(1))
      if (any(!roles %in% c("source","alternate","historical")))
        reject("rejected","legacy_linkage_role_subset","Linkage.item.type")
      refs <- vapply(items,function(x) x[["resource"]][["reference"]],character(1))
      if (anyDuplicated(refs)) reject("unsupported","legacy_linkage_distinct_refs_required","Linkage.item.resource")
    }
    output("supported_subset", "structural_subset_checked", type, checked,
           snapshot, resource, required_fields)
  }, fhirbuild_r5_inspection_error = function(e)
    output(e$status, e$code, e$path, checked, snapshot,
           required_fields = required_fields, blocked_datatype = e$blocked_datatype))
}
