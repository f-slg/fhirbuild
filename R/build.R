# Keep the construction engine in fhirviews. The Spanish API names below
# were public in the first CRAN release and remain available in 0.6.0.

fail <- function(message, class = "fhirbuild_error", ...) {
  stop(structure(c(list(message = message, call = NULL), list(...)),
                 class = unique(c(class, "fhirbuild_error", "error", "condition"))))
}

is_scalar_text <- function(x) {
  is.character(x) && length(x) == 1L && !is.na(x) && nzchar(x)
}

is_named_unique <- function(x) {
  nm <- names(x)
  !length(x) || (!is.null(nm) && !anyNA(nm) &&
    all(nzchar(nm)) && !anyDuplicated(nm))
}

baseline_types <- c("Patient", "Observation", "Encounter", "Condition",
                    "Immunization", "Specimen", "DiagnosticReport")

# Newer versions of fhirviews say which types they can build.
supported_types <- function() {
  if (!"fhir_mapping_resources" %in% getNamespaceExports("fhirviews")) return(baseline_types)
  # A table whose other columns say how much each type has been tested.
  as.character(getExportedValue("fhirviews", "fhir_mapping_resources")()$resource)
}

#' Declare an explicit R4 mapping.
build_mapping <- function(resource, fields = character(), constants = list(),
                          references = character()) {
  if (!is_scalar_text(resource) || !resource %in% supported_types()) {
    fail("Resource type is not supported by the installed fhirviews.",
         "fhirbuild_mapping_error")
  }
  if (!is.character(fields) || anyNA(fields) ||
      any(!nzchar(fields)) || !is_named_unique(fields)) {
    fail("fields must be uniquely named source-column strings.",
         "fhirbuild_mapping_error")
  }
  if (!is.list(constants) || !is_named_unique(constants) ||
      !is.character(references) || anyNA(references) ||
      any(!nzchar(references)) || !is_named_unique(references)) {
    fail("constants or references are not valid named mappings.",
         "fhirbuild_mapping_error")
  }
  # The dependency validates FHIR targets, overlaps, required id mapping,
  # reference types and the supported R4 mapping path grammar.
  engine <- fhirviews::fhir_mapa(resource, campos = fields,
                                constantes = constants,
                                referencias = references)
  structure(list(resource = resource, fields = fields, constants = constants,
                 references = references, engine = engine),
            class = "fhirbuild_mapping")
}

#' Describe one source table and its explicit mapping.
build_source <- function(data, mapping) {
  if (!inherits(mapping, "fhirbuild_mapping")) {
    fail("mapping must be created by build_mapping().",
         "fhirbuild_mapping_error")
  }
  if (!is.data.frame(data) || !is_named_unique(data)) {
    fail("data must be a data.frame with unique, non-empty column names.",
         "fhirbuild_source_error")
  }
  missing <- setdiff(unname(mapping$fields), names(data))
  if (length(missing)) {
    fail(paste0("Source is missing mapped columns: ", paste(missing, collapse = ", ")),
         "fhirbuild_source_error", columns = missing)
  }
  structure(list(data = data, mapping = mapping), class = "fhirbuild_source")
}

empty_references <- function() {
  data.frame(source = character(), path = character(), target = character(),
             resolution = character(), stringsAsFactors = FALSE)
}

# Collect literal references; identifier-only and display-only References
# cannot be graph-resolved and remain the responsibility of profile validation.
walk_references <- function(object, source, path = "") {
  if (!is.list(object)) return(empty_references())
  nms <- names(object)
  out <- list()
  for (i in seq_along(object)) {
    named <- !is.null(nms) && nzchar(nms[[i]])
    name <- if (named) nms[[i]] else paste0("[", i - 1L, "]")
    current <- if (!named) paste0(path, name) else if (nzchar(path)) {
      paste0(path, ".", name)
    } else name
    value <- object[[i]]
    if (named && identical(name, "reference") && !is.list(value)) {
      if (!is_scalar_text(value)) {
        fail(paste0("Invalid literal reference at ", current, "."),
             "fhirbuild_reference_error", source = source, path = current)
      }
      out[[length(out) + 1L]] <- data.frame(
        source = source, path = current, target = value,
        resolution = "", stringsAsFactors = FALSE)
    } else if (is.list(value)) {
      found <- walk_references(value, source, current)
      if (nrow(found)) out[[length(out) + 1L]] <- found
    }
  }
  if (length(out)) do.call(rbind, out) else empty_references()
}

resource_keys <- function(resources) {
  keys <- vapply(resources, function(r) {
    type <- r[["resourceType"]]
    id <- r[["id"]]
    if (!is_scalar_text(type) || !type %in% supported_types() ||
        !is_scalar_text(id) || !grepl("^[A-Za-z0-9.-]{1,64}$", id)) {
      fail("Every resource needs a supported R4 type and a valid logical id.",
           "fhirbuild_identity_error")
    }
    paste(type, id, sep = "/")
  }, character(1))
  if (anyDuplicated(keys)) {
    repeated <- unique(keys[duplicated(keys)])
    fail(paste0("Duplicate resource identities: ",
                paste(repeated, collapse = ", ")),
         "fhirbuild_identity_error", keys = repeated)
  }
  keys
}

inspect_graph <- function(resources, policy) {
  keys <- resource_keys(resources)
  refs <- if (length(resources)) {
    do.call(rbind, lapply(seq_along(resources), function(i) {
      walk_references(resources[[i]], keys[[i]])
    }))
  } else empty_references()
  row.names(refs) <- NULL
  if (nrow(refs)) {
    internal <- refs$target %in% keys
    relative <- grepl("^[A-Z][A-Za-z0-9]*/[A-Za-z0-9.-]{1,64}$",
                     refs$target)
    # A "#id" must name a resource contained in the same root resource.
    held <- lapply(resources, function(r) {
      vapply(r[["contained"]], function(x) paste0("#", x[["id"]]), character(1))
    })
    contained <- unlist(Map(function(target, i) target %in% held[[i]],
                            refs$target, match(refs$source, keys)), use.names = FALSE)
    # Versioned and URN references are not resolved by this MVP.
    # Only explicit absolute HTTP(S) or simple relative targets can be
    # deferred to an external environment.
    external_url <- grepl("^https?://[^[:space:]]+$", refs$target)
    malformed <- !(relative | external_url | contained)
    refs$resolution <- ifelse(internal, "local", ifelse(contained, "contained", ifelse(
      relative, "missing", ifelse(external_url, "external", "unsupported"))))
    bad <- malformed | (!internal & !contained & policy == "closed")
    if (any(bad)) {
      fail(paste0("Graph has ", sum(bad),
                  " unresolved or unsupported literal reference(s)."),
           "fhirbuild_reference_error", references = refs[bad, , drop = FALSE])
    }
  }
  list(keys = keys, references = refs)
}

#' Build a write-free, linked set of resources.
build_graph <- function(sources, reference_policy = c("closed", "allow_external")) {
  reference_policy <- match.arg(reference_policy)
  if (!is.list(sources) || !is_named_unique(sources) ||
      !all(vapply(sources, inherits, logical(1), "fhirbuild_source"))) {
    fail("sources must be a uniquely named list of build_source() objects.",
         "fhirbuild_source_error")
  }
  chunks <- lapply(sources, function(source) {
    fhirviews::fhir_desde_tabla(source$data, source$mapping$engine)
  })
  resources <- if (length(chunks)) {
    # Reassemble through the class' public concatenation method, which retains
    # the original decimal source representations. Avoid subsetting/reparsing.
    do.call(c, unname(chunks))
  } else fhirviews::fhir_recursos(NULL)
  info <- inspect_graph(resources, reference_policy)
  manifest <- data.frame(key = info$keys,
                         source = as.character(rep(names(sources), lengths(chunks))),
                         stringsAsFactors = FALSE)
  structure(list(resources = resources, manifest = manifest,
                 references = info$references,
                 reference_policy = reference_policy),
            class = "fhirbuild_graph")
}

assert_graph <- function(graph) {
  if (!inherits(graph, "fhirbuild_graph")) {
    fail("graph must be created by build_graph().", "fhirbuild_graph_error")
  }
  invisible(graph)
}

#' Return the identities, source names, and literal-reference resolutions.
build_manifest <- function(graph) {
  assert_graph(graph)
  # Graph data stays local; logical ids can be sensitive outside synthetic demos.
  list(resources = graph$manifest, references = graph$references)
}

#' Return the dependency's lossless resource collection.
build_resources <- function(graph) {
  assert_graph(graph)
  graph$resources
}

print.fhirbuild_graph <- function(x, ...) {
  cat("<fhirbuild_graph>", nrow(x$manifest), "resource(s);",
      nrow(x$references), "literal reference(s); policy:",
      x$reference_policy, "\n")
  invisible(x)
}
