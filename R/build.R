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

#' Declare an explicit R4 mapping.
build_mapping <- function(resource, fields = character(), constants = list(),
                          references = character()) {
  assert_resource(resource)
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
             resolution = character(), context = character(),
             resolved_key = character(), stringsAsFactors = FALSE)
}

# These are URI-valued fields, not Reference.reference in R4. Expression's
# required language distinguishes an Expression from a Reference object.
# Upstream mapping validation remains responsible for URI lexemes and types.
is_reference_literal <- function(resource_type, path, object) {
  normalized <- gsub("\\[[0-9]+\\]", "", path)
  if (identical(resource_type, "DetectedIssue") &&
      identical(normalized, "reference")) return(FALSE)
  if (identical(resource_type, "Immunization") &&
      identical(normalized, "education.reference")) return(FALSE)
  if (is_scalar_text(object[["language"]])) return(FALSE)
  TRUE
}

# Each contained resource is scanned independently with its actual resource type
# and the host's shared namespace. Identifier/display-only References, URI and
# canonical fields do not acquire graph target semantics here.
walk_references <- function(object, source, resource_type,
                            context = source, prefix = "", path = "") {
  # Collect scalar reference records during the same depth-first walk.
  # Materialize one frame per resource, not an empty frame and repeated
  # rbind at every nested node. Preserve traversal, paths and refusal rules.
  paths <- character()
  targets <- character()
  visit <- function(object, path) {
    if (!is.list(object)) return(invisible(NULL))
    nms <- names(object)
    for (i in seq_along(object)) {
      named <- !is.null(nms) && nzchar(nms[[i]])
      name <- if (named) nms[[i]] else paste0("[", i - 1L, "]")
      current <- if (!named) paste0(path, name) else if (nzchar(path)) {
        paste0(path, ".", name)
      } else name
      value <- object[[i]]
      if (!nzchar(path) && identical(name, "contained")) next
      if (named && identical(name, "reference") && !is.list(value) &&
          is_reference_literal(resource_type, current, object)) {
        display_path <- paste0(prefix, current)
        if (!is_scalar_text(value)) {
          fail(paste0("Invalid literal reference at ", display_path, "."),
               "fhirbuild_reference_error", source = source, path = display_path)
        }
        paths <<- c(paths, display_path)
        targets <<- c(targets, value)
      } else if (is.list(value)) {
        visit(value, current)
      }
    }
    invisible(NULL)
  }
  visit(object, path)
  n <- length(paths)
  if (!n) return(empty_references())
  data.frame(source = rep(source, n), path = paths, target = targets,
    resolution = rep("", n), context = rep(context, n),
    resolved_key = rep(NA_character_, n), stringsAsFactors = FALSE)
}

resource_key <- function(r, types) {
  type <- r[["resourceType"]]
  id <- r[["id"]]
  if (!is_scalar_text(type) || !type %in% types ||
      !is_scalar_text(id) || !grepl("^[A-Za-z0-9.-]{1,64}$", id)) {
    fail("Every resource needs a supported R4 type and a valid logical id.",
         "fhirbuild_identity_error")
  }
  paste(type, id, sep = "/")
}

resource_keys <- function(resources, types) {
  keys <- vapply(resources, resource_key, character(1), types = types)
  if (anyDuplicated(keys)) {
    repeated <- unique(keys[duplicated(keys)])
    fail(paste0("Duplicate resource identities: ",
                paste(repeated, collapse = ", ")),
         "fhirbuild_identity_error", keys = repeated)
  }
  keys
}

# Versioned relative references have identity Type/id/_history/version. A
# logical resource match is insufficient: only its explicit meta.versionId
# can establish that exact local version. Use the installed R4 engine's
# public StructureDefinition-derived field help to admit a literal only when
# its actual (including contained) resource/path is a unique Reference and
# the referenced type is allowed. Older engines lacking this help fail closed.
history_pattern <- "^[A-Z][A-Za-z0-9]*/[A-Za-z0-9.-]{1,64}/_history/[A-Za-z0-9.-]{1,64}$"

history_reference_verified <- function(resource_type, path, target, types, cache) {
  if (!resource_type %in% types || !grepl(history_pattern, target) ||
      !endsWith(path, ".reference")) return(FALSE)
  target_type <- sub("/.*$", "", target)
  if (!target_type %in% types) return(FALSE)
  parent <- sub("[.]reference$", "", path)
  parent <- gsub("\\[[0-9]+\\]", "[0]", parent)
  depth <- lengths(strsplit(parent, ".", fixed = TRUE)) - 1L
  if (depth < 0L || depth > 5L) return(FALSE)
  cache_key <- paste(resource_type, depth, sep = "|")
  if (!exists(cache_key, envir = cache, inherits = FALSE)) {
    fields <- tryCatch({
      helper <- getExportedValue("fhirviews", "fhir_mapping_fields")
      helper(resource_type, depth = depth)
    }, error = function(e) NULL)
    assign(cache_key, fields, envir = cache)
  }
  fields <- get(cache_key, envir = cache, inherits = FALSE)
  if (!is.data.frame(fields) || !all(c("field","type","references") %in% names(fields)))
    return(FALSE)
  hits <- which(fields$field == parent & fields$type == "Reference")
  if (length(hits) != 1L || is.na(fields$references[hits])) return(FALSE)
  allowed <- trimws(strsplit(fields$references[hits], ",", fixed = TRUE)[[1L]])
  target_type %in% allowed || "Resource" %in% allowed
}

inspect_resource <- function(resource, key, types, key_index, version_index,
                             history_cache, policy) {
  contained <- resource[["contained"]]
  local_ids <- if (length(contained)) {
    vapply(contained, function(child) {
      resource_key(child, types)
      if (length(child[["contained"]])) {
        fail("Nested contained resources are not supported in an R4 graph.",
             "fhirbuild_reference_error", source = key)
      }
      child[["id"]]
    }, character(1))
  } else character()
  if (anyDuplicated(local_ids)) {
    fail("Contained ids must be unique within their host resource.",
         "fhirbuild_identity_error", source = key)
  }
  refs <- walk_references(resource, key, resource[["resourceType"]])
  for (i in seq_along(contained)) {
    child <- contained[[i]]
    refs <- rbind(refs, walk_references(
      child, key, child[["resourceType"]],
      context = paste0(key, "#", local_ids[[i]]),
      prefix = paste0("contained[", i - 1L, "].")))
  }
  if (!nrow(refs)) return(refs)

  relative <- grepl("^[A-Z][A-Za-z0-9]*/[A-Za-z0-9.-]{1,64}$", refs$target)
  absolute <- grepl("^https?://[^[:space:]]+$", refs$target)
  local <- vapply(refs$target, exists, logical(1),
                  envir = key_index, inherits = FALSE)
  fragment <- grepl("^#[A-Za-z0-9.-]{1,64}$", refs$target)
  fragment_local <- fragment & substring(refs$target, 2L) %in% local_ids
  containing <- refs$target == "#" & refs$context != key
  refs$resolution <- ifelse(local, "local", ifelse(fragment_local, "contained",
    ifelse(containing, "containing", ifelse(relative, "missing",
      ifelse(absolute, "external", "unsupported")))))
  refs$resolved_key[local] <- refs$target[local]
  if (any(fragment_local)) {
    refs$resolved_key[fragment_local] <- paste0(key, refs$target[fragment_local])
  }
  refs$resolved_key[containing] <- key
  # Admit a versioned target only at a verified R4 Reference path. Select
  # the real resource context: never apply the host schema to a contained child.
  for (i in which(grepl(history_pattern, refs$target))) {
    context_type <- resource[["resourceType"]]
    path <- refs$path[[i]]
    if (refs$context[[i]] != key) {
      child_id <- substring(refs$context[[i]], nchar(key) + 2L)
      child <- match(child_id, local_ids)
      if (is.na(child)) next
      context_type <- contained[[child]][["resourceType"]]
      prefix <- paste0("contained[", child - 1L, "].")
      if (!startsWith(path, prefix)) next
      path <- substring(path, nchar(prefix) + 1L)
    }
    if (!history_reference_verified(context_type, path, refs$target[[i]],
                                    types, history_cache)) next
    exact <- exists(refs$target[[i]], envir = version_index, inherits = FALSE)
    refs$resolution[[i]] <- if (exact) "history_local" else "history_missing"
    if (exact) refs$resolved_key[[i]] <- refs$target[[i]]
  }
  # A fragment cannot be external to its host. Never permit unsupported
  # paths/types, unresolved local fragments or arbitrary URN schemes.
  bad <- refs$resolution == "unsupported" |
    (refs$resolution %in% c("missing", "external", "history_missing") & policy == "closed")
  if (any(bad)) {
    fail(paste0("Graph has ", sum(bad),
                " unresolved or unsupported literal reference(s)."),
         "fhirbuild_reference_error", references = refs[bad, , drop = FALSE])
  }
  refs
}

inspect_graph <- function(resources, policy) {
  capabilities <- build_capabilities()
  types <- capabilities$resource
  keys <- resource_keys(resources, types)
  # Build one hash index for the whole graph, avoiding repeated scans per row.
  key_index <- new.env(hash = TRUE, parent = emptyenv())
  for (key in keys) assign(key, TRUE, envir = key_index)
  version_index <- new.env(hash = TRUE, parent = emptyenv())
  history_cache <- new.env(hash = TRUE, parent = emptyenv())
  for (i in seq_along(resources)) {
    version <- resources[[i]][["meta"]][["versionId"]]
    if (is_scalar_text(version) && grepl("^[A-Za-z0-9.-]{1,64}$", version)) {
      assign(paste(keys[[i]], "_history", version, sep = "/"), TRUE,
             envir = version_index)
    }
  }
  refs <- if (length(resources)) {
    do.call(rbind, lapply(seq_along(resources), function(i) {
      inspect_resource(resources[[i]], keys[[i]], types, key_index, version_index,
                       history_cache, policy)
    }))
  } else empty_references()
  row.names(refs) <- NULL
  levels <- capabilities$level[match(sub("/.*$", "", keys), types)]
  list(keys = keys, references = refs, levels = levels)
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
                         level = info$levels, stringsAsFactors = FALSE)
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
