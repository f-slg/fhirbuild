# Convert resource objects to NDJSON through the dependency. Reading the lines
# without reparsing means decimal source lexemes remain intact inside a Bundle.
resource_json <- function(resources) {
  folder <- tempfile("fhirbuild-")
  if (!dir.create(folder, mode = "0700")) {
    fail("Could not prepare a local temporary directory.",
         "fhirbuild_serialization_error")
  }
  on.exit(unlink(folder, recursive = TRUE), add = TRUE)
  file <- file.path(folder, "resources.ndjson")
  fhirviews::fhir_escribir(resources, file, formato = "ndjson")
  readLines(file, encoding = "UTF-8", warn = FALSE)
}

json_quote <- function(x) {
  as.character(jsonlite::toJSON(x, auto_unbox = TRUE, null = "null"))
}

#' Serialize an offline R4 Bundle preview; never sends a request.
build_bundle_json <- function(graph, type = c("collection", "transaction"),
                              base_url = NULL) {
  assert_graph(graph)
  type <- match.arg(type)
  resources <- graph$resources
  info <- inspect_graph(resources, graph$reference_policy)
  lines <- resource_json(resources)
  if (length(lines) != length(info$keys)) {
    fail("Resource serialization count does not match graph identities.",
         "fhirbuild_serialization_error")
  }
  # R4 Bundles require unversioned fullUrls for entries with an identity.
  # A RESTful root also allows relative Type/id references to resolve locally.
  if (length(lines) || !is.null(base_url)) {
    if (!is_scalar_text(base_url) ||
        !grepl("^https?://[^/?#@[:space:]]+(/[^?#[:space:]]*)?$", base_url) ||
        grepl("/_history(/|$)", base_url)) {
      fail("A non-empty Bundle needs an explicit unversioned HTTP(S) base_url.",
           "fhirbuild_serialization_error")
    }
    root <- sub("/+$", "", base_url)
    full_urls <- vapply(paste0(root, "/", info$keys), json_quote, character(1))
  } else full_urls <- character()
  entries <- if (type == "collection") {
    paste0('{"fullUrl":', full_urls, ',"resource":', lines, '}')
  } else {
    paste0('{"fullUrl":', full_urls, ',"resource":', lines,
           ',"request":{"method":"PUT","url":',
           vapply(info$keys, json_quote, character(1)), '}}')
  }
  # A collection can contain zero entries. Empty transaction previews are
  # rejected to make intended write operations explicit.
  if (!length(lines) && identical(type, "transaction")) {
    fail("Cannot create an empty transaction preview.", "fhirbuild_graph_error")
  }
  prefix <- paste0('{"resourceType":"Bundle","type":', json_quote(type))
  if (!length(lines)) return(paste0(prefix, '}'))
  paste0(prefix, ',"entry":[', paste(entries, collapse = ","), ']}')
}

#' Save a local resource graph without overwriting by default.
build_write <- function(graph, path,
                        format = c("ndjson", "collection", "transaction"),
                        overwrite = FALSE, base_url = NULL) {
  assert_graph(graph)
  format <- match.arg(format)
  if (!is_scalar_text(path) || !is.logical(overwrite) ||
      length(overwrite) != 1L || is.na(overwrite)) {
    fail("path and overwrite must be a scalar path and logical flag.",
         "fhirbuild_serialization_error")
  }
  if (!dir.exists(dirname(path)) || dir.exists(path)) {
    fail("Output must be a file in an existing directory.",
         "fhirbuild_serialization_error")
  }
  if (!overwrite && file.exists(path)) {
    fail("Output exists; set overwrite = TRUE only to replace it.",
         "fhirbuild_serialization_error")
  }
  inspect_graph(graph$resources, graph$reference_policy)
  # Build all content before opening an output file. Use a staging file on
  # the same filesystem, then copy with an explicit overwrite policy.
  lines <- if (format == "ndjson") resource_json(graph$resources) else
    build_bundle_json(graph, format, base_url = base_url)
  staged <- tempfile(pattern = ".fhirbuild-", tmpdir = dirname(path))
  on.exit(unlink(staged), add = TRUE)
  if (!file.create(staged)) {
    fail("Could not prepare the output staging file.",
         "fhirbuild_serialization_error")
  }
  if (.Platform$OS.type == "unix") Sys.chmod(staged, mode = "0600")
  writeLines(enc2utf8(lines), staged, useBytes = TRUE)
  if (!file.copy(staged, path, overwrite = overwrite)) {
    fail("Could not write output file.", "fhirbuild_serialization_error")
  }
  invisible(path)
}
