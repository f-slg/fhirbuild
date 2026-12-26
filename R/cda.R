# A deliberately restricted, synthetic-only CDA archive adapter.
cda_error <- function(code) {
  fail("Synthetic CDA archive adapter rejected input or failed its contract.",
       "fhirbuild_cda_error", code = code)
}

#' Archive one synthetic CDA R2 XML document as R4 DocumentReference/Binary.
build_cda_archive <- function(document, target = "4.0.1") {
  if (!is_scalar_text(target) || !identical(target, "4.0.1"))
    cda_error("unsupported_target")
  if (!requireNamespace("xml2", quietly = TRUE) ||
      !requireNamespace("digest", quietly = TRUE))
    cda_error("optional_dependency_unavailable")
  # Raw bytes are mandatory to ensure exact preservation of the input.
  if (!is.raw(document) || !length(document) || length(document) > 1048576L)
    cda_error("input_limit_or_type")
  if (any(document == as.raw(0L))) cda_error("encoding_not_utf8")
  txt <- tryCatch(rawToChar(document), error = function(e) cda_error("invalid_input"))
  if (is.na(iconv(txt, from = "UTF-8", to = "UTF-8", sub = NA_character_)))
    cda_error("encoding_not_utf8")
  Encoding(txt) <- "UTF-8"
  # Reject every markup declaration before libxml parses it. This intentionally
  # excludes DTDs, entities, comments and CDATA in this narrow archive contract.
  # No UTF-16/32, alternate encodings, NUL obfuscation or processing instructions.
  if (grepl("<!", txt, fixed = TRUE)) cda_error("markup_declaration_forbidden")
  # A declaration has mandatory whitespace after xml and version first.
  # xml-stylesheet is a processing instruction, never a declaration.
  declaration_pattern <- paste0("^<\\?xml[[:space:]]+version[[:space:]]*=",
    "[[:space:]]*(['\"])1\\.0\\1",
    "([[:space:]]+encoding[[:space:]]*=[[:space:]]*(['\"])[A-Za-z][A-Za-z0-9._-]*\\3)?",
    "([[:space:]]+standalone[[:space:]]*=[[:space:]]*(['\"])(yes|no)\\5)?",
    "[[:space:]]*\\?>")
  header <- regexpr(declaration_pattern, txt, perl = TRUE)
  if (header[[1L]] > 0L) {
    declaration <- regmatches(txt, header)
    if (grepl("encoding", declaration, ignore.case = TRUE) &&
        !grepl("encoding\\s*=\\s*(['\"])UTF-8\\1", declaration,
               perl = TRUE, ignore.case = TRUE))
      cda_error("encoding_not_utf8")
    remainder <- substring(txt, attr(header, "match.length") + 1L)
  } else remainder <- txt
  if (grepl("<?", remainder, fixed = TRUE)) cda_error("processing_instruction_forbidden")
  doc <- tryCatch(suppressWarnings(xml2::read_xml(document,
    encoding = "UTF-8", options = "NONET")), error = function(e) cda_error("invalid_xml"))
  # No DTDLOAD, NOENT, XINCLUDE, HUGE, RECOVER or network resolution.
  root <- xml2::xml_root(doc)
  if (xml2::xml_name(root) != "ClinicalDocument" ||
      !length(xml2::xml_find_all(root,
        "self::*[local-name()='ClinicalDocument' and namespace-uri()='urn:hl7-org:v3']")))
    cda_error("unsupported_root")
  nodes <- xml2::xml_find_all(doc, "//*")
  if (length(nodes) > 10000L) cda_error("node_limit")
  # Standard libxml depth restrictions remain active during parse; stricter
  # application cap applied after bounded parse.
  depth <- nchar(gsub("[^/]", "", xml2::xml_path(nodes)))
  if (any(depth > 64L)) cda_error("depth_limit")
  if (length(xml2::xml_find_all(doc, "//*[namespace-uri()='http://www.w3.org/2001/XInclude']")))
    cda_error("xinclude_forbidden")
  one <- function(name) {
    x <- xml2::xml_find_all(root, paste0("./*[local-name()='", name,
      "' and namespace-uri()='urn:hl7-org:v3']"))
    if (length(x) != 1L) cda_error("missing_or_duplicate_header")
    x[[1L]]
  }
  type_id <- one("typeId")
  if (!identical(xml2::xml_attr(type_id, "root"), "2.16.840.1.113883.1.3") ||
      !identical(xml2::xml_attr(type_id, "extension"), "POCD_HD000040"))
    cda_error("unsupported_cda_type")
  id <- one("id")
  extension <- xml2::xml_attr(id, "extension")
  if (!identical(xml2::xml_attr(id, "root"), "2.25.0") ||
      !is_scalar_text(extension) || !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$", extension))
    cda_error("synthetic_scope")
  # The reserved synthetic OID and extension do not deidentify arbitrary XML.
  # Source document is retained as an opaque payload; no clinical content is
  # interpreted. Do not pass real patient documents.
  for (n in c("code", "effectiveTime", "confidentialityCode",
              "recordTarget", "author", "custodian", "component")) one(n)
  # Local opt-in marker: require a clearly synthetic title, without converting
  # source title into a new clinical document title.
  if (!startsWith(xml2::xml_text(one("title")), "DEMO "))
    cda_error("synthetic_scope")
  signature_markup <- length(xml2::xml_find_all(doc,
    "//*[local-name()='Signature' and namespace-uri()='http://www.w3.org/2000/09/xmldsig#']")) > 0L
  legal_attestation <- length(xml2::xml_find_all(root,
    "./*[local-name()='legalAuthenticator' and namespace-uri()='urn:hl7-org:v3']")) > 0L
  hash <- digest::digest(document, algo = "sha256", serialize = FALSE)
  # Use the full SHA-256 hexadecimal digest as an id (exactly 64 characters);
  # resource types give separate logical namespaces for both resources.
  root_url <- "https://example.invalid/fhir/"
  binary <- list(resourceType = "Binary", id = hash,
                 contentType = "application/xml", data = jsonlite::base64_enc(document))
  # Attachment.hash is SHA-1 in R4. Preserve SHA-256 in the separate local
  # audit envelope, not in a field with incompatible semantics.
  attachment <- list(contentType = "application/xml",
    url = paste0("Binary/", hash), size = length(document),
    hash = jsonlite::base64_enc(digest::digest(document, algo = "sha1",
                                               serialize = FALSE, raw = TRUE)))
  reference <- list(resourceType = "DocumentReference", id = hash,
    masterIdentifier = list(system = "urn:oid:2.25.0", value = extension),
    status = "current", content = list(list(attachment = attachment)))
  bundle <- list(resourceType = "Bundle", type = "collection", entry = list(
    list(fullUrl = paste0(root_url, "DocumentReference/", hash), resource = reference),
    list(fullUrl = paste0(root_url, "Binary/", hash), resource = binary)))
  if (!identical(jsonlite::base64_dec(binary$data), document))
    cda_error("preservation_failure")
  list(target = target, mapping = "synthetic-cda-opaque-archive-v1",
       source_sha256 = hash,
       source_bytes = length(document),
       signature = list(markup_present = signature_markup,
                        legal_authenticator_present = legal_attestation,
                        verified = FALSE, transferred = FALSE),
       ledger = list(preserved = "original XML bytes and document identifier",
         unmapped = "all clinical narrative, header semantics, sections and coded entries remain opaque in Binary",
         status_policy = "current refers to the new archive reference, not original CDA clinical or legal status",
         signature_policy = "original markup preserved only; no signature transferred or validated"),
       bundle = bundle)
}
