# Keep the construction engine in fhirviews. The Spanish API names below
# were public in the first CRAN release and remain available in 0.6.0.

fail <- function(message, class = "fhirbuild_error", ...) {
  stop(structure(c(list(message = message, call = NULL), list(...)),
                 class = unique(c(class, "fhirbuild_error", "error", "condition"))))
}

is_scalar_text <- function(x) {
  is.character(x) && length(x) == 1L && !is.na(x) && validEnc(x) && nzchar(x)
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

# These R4 elements are URIs. In particular, a vaccine information sheet
# does not describe a FHIR resource that must be present in the graph.
is_reference_uri <- function(object, path, resource_type) {
  identical(object[["resourceType"]], "DetectedIssue") ||
    (identical(resource_type, "Immunization") &&
       grepl("(^|[.])education\\[[0-9]+\\]$", path)) ||
    # Expression.language is required on Expression and absent on Reference.
    ((is_scalar_text(object[["language"]]) || !is.null(object[["_language"]])) &&
       grepl("(^|[.])(expression|criteria|condition|[a-zA-Z]+Expression)$", path))
}

# A type can be checked against local identities, never an arbitrary URL.
reference_type_agrees <- function(declared, target, host) {
  if (!is_scalar_text(declared)) return(FALSE)
  expected <- NULL
  if (grepl("^[A-Z][A-Za-z0-9]*/", target)) {
    expected <- sub("/.*", "", target)
  } else if (target == "#") {
    expected <- host[["resourceType"]]
  } else if (startsWith(target, "#")) {
    id <- substring(target, 2L)
    for (child in host[["contained"]]) {
      if (identical(child[["id"]], id)) expected <- child[["resourceType"]]
    }
  }
  is.null(expected) ||
    sub("^https?://hl7[.]org/fhir/StructureDefinition/", "", declared) == expected
}

# Collect named character values in traversal order. Materialize the manifest
# once, instead of allocating a data frame at every nested JSON element.
walk_references <- function(object, source, path = "", resource_type = NULL,
                            host = object) {
  if (!is.null(object[["resourceType"]])) resource_type <- object[["resourceType"]]
  nms <- names(object)
  out <- list()
  for (i in seq_along(object)) {
    value <- object[[i]]
    named <- !is.null(nms) && nzchar(nms[[i]])
    if (!is.list(value) && !(named && identical(nms[[i]], "reference"))) next
    name <- if (named) nms[[i]] else paste0("[", i - 1L, "]")
    current <- if (!named) paste0(path, name) else if (nzchar(path)) {
      paste0(path, ".", name)
    } else name
    if (!is.list(value)) {
      if (is_reference_uri(object, path, resource_type)) next
      if (!is_scalar_text(value)) {
        fail(paste0("Invalid literal reference at ", current, "."),
             "fhirbuild_reference_error", source = source, path = current)
      }
      if ("type" %in% nms &&
          !reference_type_agrees(object[["type"]], value, host)) {
        fail(paste0("Reference.type disagrees with the target at ", current, "."),
             "fhirbuild_reference_error", source = source, path = current)
      }
      out[[length(out) + 1L]] <- structure(value, names = current)
    } else {
      found <- walk_references(value, source, current, resource_type, host)
      if (length(found)) out[[length(out) + 1L]] <- found
    }
  }
  unlist(out, use.names = TRUE)
}

valid_id <- function(id) {
  is_scalar_text(id) && grepl("^[A-Za-z0-9.-]{1,64}\\z", id, perl = TRUE)
}

resource_keys <- function(resources, types) {
  keys <- vapply(resources, function(r) {
    type <- r[["resourceType"]]
    id <- r[["id"]]
    if (!is_scalar_text(type) || !type %in% types || !valid_id(id)) {
      fail("Every resource needs a supported R4 type and a valid logical id.",
           "fhirbuild_identity_error")
    }
    paste(type, id, sep = "/")
  }, character(1))
  if (anyDuplicated(keys)) {
    repeated <- unique(keys[duplicated(keys)])
    fail(paste0("Duplicate resource identities: ", length(repeated), "."),
         "fhirbuild_identity_error", keys = repeated)
  }
  keys
}

# The host scopes all its fragments, even when two hosts reuse the same id.
contained_keys <- function(resource, key) {
  children <- resource[["contained"]]
  if (!length(children)) return(character())
  ids <- vapply(children, function(child) {
    if (!is.list(child) || !is_scalar_text(child[["resourceType"]])) {
      fail("Invalid contained resource.", "fhirbuild_identity_error", source = key)
    }
    if (length(child[["contained"]])) {
      fail("Contained resources cannot be nested.",
           "fhirbuild_reference_error", source = key)
    }
    id <- child[["id"]]
    # A contained resource referring back to its host can lack an id.
    if (is.null(id)) return(NA_character_)
    if (!valid_id(id)) {
      fail("Invalid contained id.", "fhirbuild_identity_error", source = key)
    }
    id
  }, character(1))
  ids <- ids[!is.na(ids)]
  if (anyDuplicated(ids)) {
    fail("Duplicate contained ids in one resource.",
         "fhirbuild_identity_error", source = key)
  }
  if (length(ids)) paste0(key, "#", ids) else character()
}

# Lexical checks only. Never use the URL to retrieve a target.
is_http_url <- function(url) {
  host <- "[a-z0-9_][a-z0-9_-]*(?:[.][a-z0-9_][a-z0-9_-]*)*[.]?"
  ipv6 <- "\\[(?![0-9a-f:.]*:::)[0-9a-f]*:[0-9a-f]*:[0-9a-f:.]*\\]"
  pattern <- paste0("^https?://(?:", host, "|", ipv6, ")",
                    "(?::([0-9]{1,5}))?(?:[/?#]|$)")
  matches <- regexec(pattern, url, perl = TRUE, ignore.case = TRUE)
  !grepl("[[:space:][:cntrl:]\\\\]", url) &
    vapply(regmatches(url, matches), function(parts) {
      if (!length(parts)) return(FALSE)
      if (!nzchar(parts[[2L]])) return(TRUE)
      port <- as.integer(parts[[2L]])
      port >= 1L && port <= 65535L
    }, logical(1))
}

# A versioned relative reference names one exact version. Matching the logical
# id is not enough: only an explicit meta.versionId identifies that version.
history_pattern <- paste0("^[A-Z][A-Za-z0-9]*/[A-Za-z0-9.-]{1,64}",
                          "/_history/[A-Za-z0-9.-]{1,64}\\z")

resource_versions <- function(resources, keys) {
  versions <- vapply(resources, function(r) {
    version <- r[["meta"]][["versionId"]]
    if (valid_id(version)) version else NA_character_
  }, character(1))
  paste0(keys, "/_history/", versions)[!is.na(versions)]
}

# Admit a versioned reference only where the engine's own field table says
# that this path is a Reference to that type. Engines without the table
# cannot confirm it, so the reference stays unsupported.
history_allowed <- function(resource_type, path, target, types, cache) {
  target_type <- sub("/.*$", "", target)
  if (!resource_type %in% types || !target_type %in% types) return(FALSE)
  parent <- gsub("\\[[0-9]+\\]", "[0]", sub("[.]reference$", "", path))
  depth <- lengths(strsplit(parent, ".", fixed = TRUE)) - 1L
  if (depth > 5L || !has_engine_api("fhir_mapping_fields")) return(FALSE)
  cache_key <- paste(resource_type, depth)
  if (is.null(cache[[cache_key]])) {
    cache[[cache_key]] <- engine_api("fhir_mapping_fields")(resource_type,
                                                            depth = depth)
  }
  fields <- cache[[cache_key]]
  hit <- which(fields$field == parent & fields$type == "Reference")
  if (length(hit) != 1L || is.na(fields$references[hit])) return(FALSE)
  allowed <- trimws(strsplit(fields$references[hit], ",", fixed = TRUE)[[1L]])
  any(c(target_type, "Resource") %in% allowed)
}

# Say which resource holds each link: the host or one of its contained ones.
reference_owner <- function(resource, key, path) {
  if (!startsWith(path, "contained[")) {
    return(list(type = resource[["resourceType"]], context = key, path = path))
  }
  index <- as.integer(sub("^contained\\[([0-9]+)\\].*$", "\\1", path)) + 1L
  child <- resource[["contained"]][[index]]
  id <- child[["id"]]
  list(type = child[["resourceType"]],
       context = if (is.null(id)) NA_character_ else paste0(key, "#", id),
       path = sub("^contained\\[[0-9]+\\][.]", "", path))
}

inspect_graph <- function(resources, policy) {
  capabilities <- build_capabilities()
  types <- capabilities$resource
  keys <- resource_keys(resources, types)
  held <- unlist(lapply(seq_along(resources), function(i) {
    contained_keys(resources[[i]], keys[[i]])
  }), use.names = FALSE)
  by_resource <- lapply(seq_along(resources), function(i) {
    walk_references(resources[[i]], keys[[i]])
  })
  targets <- unlist(by_resource, use.names = TRUE)
  refs <- empty_references()
  if (length(targets)) {
    host <- rep(seq_along(keys), lengths(by_resource))
    refs <- data.frame(source = keys[host],
                       path = names(targets), target = unname(targets),
                       resolution = "unsupported", context = keys[host],
                       resolved_key = NA_character_, stringsAsFactors = FALSE,
                       row.names = NULL)
    inside <- which(startsWith(refs$path, "contained["))
    refs$context[inside] <- vapply(inside, function(i) {
      reference_owner(resources[[host[[i]]]], refs$source[[i]],
                      refs$path[[i]])$context
    }, character(1))
    internal <- refs$target %in% keys
    relative <- grepl("^[A-Z][A-Za-z0-9]*/[A-Za-z0-9.-]{1,64}\\z",
                      refs$target, perl = TRUE)
    contained <- startsWith(refs$target, "#") &
      paste0(refs$source, refs$target) %in% held
    container <- refs$target == "#" & startsWith(refs$path, "contained[")
    absolute <- grepl("^https?://", refs$target, ignore.case = TRUE)
    if (any(absolute)) absolute[absolute] <- is_http_url(refs$target[absolute])
    refs$resolution[relative] <- "missing"
    refs$resolution[absolute] <- "external"
    refs$resolution[internal] <- "local"
    refs$resolution[contained] <- "contained"
    refs$resolution[container] <- "container"
    history <- which(grepl(history_pattern, refs$target, perl = TRUE))
    if (length(history)) {
      cache <- new.env(parent = emptyenv())
      history <- history[vapply(history, function(i) {
        owner <- reference_owner(resources[[host[[i]]]], refs$source[[i]],
                                 refs$path[[i]])
        history_allowed(owner$type, owner$path, refs$target[[i]], types, cache)
      }, logical(1))]
      found <- refs$target[history] %in% resource_versions(resources, keys)
      refs$resolution[history] <- ifelse(found, "history_local",
                                         "history_missing")
    }
    direct <- refs$resolution %in% c("local", "history_local")
    refs$resolved_key[direct] <- refs$target[direct]
    refs$resolved_key[contained] <- paste0(refs$source, refs$target)[contained]
    refs$resolved_key[container] <- refs$source[container]
    bad <- refs$resolution == "unsupported" |
      (policy == "closed" &
         refs$resolution %in% c("missing", "external", "history_missing"))
    if (any(bad)) {
      fail(paste0("Graph has ", sum(bad),
                  " unresolved or unsupported literal reference(s)."),
           "fhirbuild_reference_error", references = refs[bad, , drop = FALSE])
    }
  }
  list(keys = keys, references = refs,
       levels = capabilities$level[match(sub("/.*$", "", keys), types)])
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
