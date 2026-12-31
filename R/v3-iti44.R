# Synthetic-only, offline translation of one HL7 V3 NE2008 add interaction.
# This local, fail-closed grammar is not the HL7/IHE schema and does not
# implement SOAP, PIX matching, acknowledgement, registry update or validation.
v3_error <- function(code, expected = NULL, count = NULL) {
  fail("Synthetic V3 adapter rejected input or failed its local contract.",
       "fhirbuild_v3_error", code = code, expected = expected, count = count)
}

v3_xml <- function(document) {
  if (!is.raw(document) || !length(document) || length(document) > 262144L)
    v3_error("input_limit_or_type")
  if (any(document == as.raw(0L))) v3_error("encoding_not_utf8")
  txt <- tryCatch(rawToChar(document), error = function(e) v3_error("invalid_input"))
  if (is.na(iconv(txt, from = "UTF-8", to = "UTF-8", sub = NA_character_)))
    v3_error("encoding_not_utf8")
  Encoding(txt) <- "UTF-8"
  if (grepl("<!", txt, fixed = TRUE)) v3_error("markup_declaration_forbidden")
  # Genuine optional XML declaration only. Reject all PIs, including
  # xml-stylesheet, before parsing. No alternate encodings or recovery.
  declaration_pattern <- paste0("^<\\?xml[[:space:]]+version[[:space:]]*=",
    "[[:space:]]*(['\"])1\\.0\\1",
    "([[:space:]]+encoding[[:space:]]*=[[:space:]]*(['\"])UTF-8\\3)?",
    "([[:space:]]+standalone[[:space:]]*=[[:space:]]*(['\"])(yes|no)\\5)?",
    "[[:space:]]*\\?>")
  header <- regexpr(declaration_pattern, txt, perl = TRUE)
  remainder <- if (header[[1L]] > 0L) substring(txt, attr(header, "match.length") + 1L) else txt
  if (grepl("<?", remainder, fixed = TRUE)) v3_error("processing_instruction_forbidden")
  doc <- tryCatch(withCallingHandlers(xml2::read_xml(document, encoding = "UTF-8",
                                                     options = "NONET"),
    warning = function(w) v3_error("invalid_xml")),
    error = function(e) v3_error("invalid_xml"))
  all <- xml2::xml_find_all(doc, "//*")
  if (length(all) > 256L || any(nchar(gsub("[^/]", "", xml2::xml_path(all))) > 24L))
    v3_error("xml_complexity")
  if (length(xml2::xml_find_all(doc, "//*[namespace-uri()!='urn:hl7-org:v3']")) ||
      length(xml2::xml_find_all(doc, "//@*[namespace-uri()!='']")))
    v3_error("foreign_namespace")
  root <- xml2::xml_root(doc)
  if (!identical(xml2::xml_name(root), "PRPA_IN201301UV02"))
    v3_error("unsupported_interaction")
  root
}

# Every element is visited exactly once through its local grammar: exact
# children in order, exact unqualified attributes, no hidden mixed content.
# NA in the attribute specification denotes a value checked by the caller.
v3_shape <- function(node, attrs = character(), children = character(), text = FALSE) {
  # XPath attribute axis excludes namespace declarations by construction.
  attribute_nodes <- xml2::xml_find_all(node, "./@*")
  actual <- stats::setNames(xml2::xml_text(attribute_nodes), xml2::xml_name(attribute_nodes))
  if (length(actual) != length(attrs) || !setequal(as.character(names(actual)), as.character(names(attrs))))
    v3_error("unsupported_attribute", expected = names(attrs), count = length(actual))
  for (n in names(attrs)) {
    if (!is.na(attrs[[n]]) && !identical(unname(actual[[n]]), unname(attrs[[n]])))
      v3_error("unexpected_attribute_value")
  }
  child <- xml2::xml_children(node)
  if (!identical(unname(xml2::xml_name(child)), children))
    v3_error("unhandled_or_missing_element")
  if (!text && any(nzchar(trimws(xml2::xml_text(xml2::xml_find_all(node, "./text()"))))))
    v3_error("unexpected_text")
  child
}

v3_code <- function(node, code) {
  v3_shape(node, c(code = code))
  invisible(NULL)
}

v3_fixed_text <- function(node, value) {
  v3_shape(node, text = TRUE)
  if (!identical(xml2::xml_text(node), value)) v3_error("synthetic_scope")
  invisible(NULL)
}

v3_device <- function(node, kind, oid) {
  device <- v3_shape(node, c(typeCode = kind), "device")[[1L]]
  id <- v3_shape(device, c(classCode = "DEV", determinerCode = "INSTANCE"), "id")[[1L]]
  v3_shape(id, c(root = oid))
  invisible(NULL)
}

v3_demo_token <- function(x, pattern) {
  if (!is_scalar_text(x) || !grepl(pattern, x, perl = TRUE)) v3_error("synthetic_scope")
  x
}

#' Convert a restricted synthetic V3 Patient Registry Record Added payload
build_v3_patient_add <- function(document, target = "4.0.1") {
  if (!is_scalar_text(target) || !identical(target, "4.0.1"))
    v3_error("unsupported_target")
  if (!requireNamespace("xml2", quietly = TRUE) || !requireNamespace("digest", quietly = TRUE))
    v3_error("optional_dependency_unavailable")
  root <- v3_xml(document)
  h <- v3_shape(root, c(ITSVersion = "XML_1.0"),
    c("id", "creationTime", "interactionId", "processingCode", "processingModeCode",
      "acceptAckCode", "receiver", "sender", "controlActProcess"))
  v3_shape(h[[1L]], c(root = "2.999.4", extension = NA_character_))
  v3_demo_token(xml2::xml_attr(h[[1L]], "extension"), "^DEMO-MSG-[A-Z0-9]{1,20}\\z")
  v3_shape(h[[2L]], c(value = "20200101000000+0000"))
  v3_shape(h[[3L]], c(root = "2.16.840.1.113883.1.6", extension = "PRPA_IN201301UV02"))
  v3_code(h[[4L]], "T")
  v3_code(h[[5L]], "T")
  v3_code(h[[6L]], "AL")
  v3_device(h[[7L]], "RCV", "2.999.2")
  v3_device(h[[8L]], "SND", "2.999.3")
  control <- v3_shape(h[[9L]], c(classCode = "CACT", moodCode = "EVN"), c("code", "subject"))
  v3_shape(control[[1L]], c(code = "PRPA_TE201301UV02", codeSystem = "2.16.840.1.113883.1.18"))
  reg <- v3_shape(control[[2L]], c(typeCode = "SUBJ", contextConductionInd = "false"),
                  "registrationEvent")[[1L]]
  r <- v3_shape(reg, c(classCode = "REG", moodCode = "EVN"),
                c("id", "statusCode", "subject1", "custodian"))
  v3_shape(r[[1L]], c(nullFlavor = "NA"))
  v3_code(r[[2L]], "active")
  patient <- v3_shape(r[[3L]], c(typeCode = "SBJ"), "patient")[[1L]]
  p <- v3_shape(patient, c(classCode = "PAT"),
                c("id", "statusCode", "patientPerson", "providerOrganization"))
  v3_shape(p[[1L]], c(root = "2.999.1", extension = NA_character_))
  ident <- v3_demo_token(xml2::xml_attr(p[[1L]], "extension"), "^DEMO-PAT-[A-Z0-9]{1,20}\\z")
  v3_code(p[[2L]], "active")
  person <- v3_shape(p[[3L]], c(classCode = "PSN", determinerCode = "INSTANCE"),
                    c("name", "administrativeGenderCode", "birthTime"))
  parts <- v3_shape(person[[1L]], children = c("family", "given"))
  v3_shape(parts[[1L]], text = TRUE)
  v3_shape(parts[[2L]], text = TRUE)
  family <- v3_demo_token(xml2::xml_text(parts[[1L]]), "^DemoFamily[A-Z]{1,4}\\z")
  given <- v3_demo_token(xml2::xml_text(parts[[2L]]), "^DemoGiven[A-Z]{1,4}\\z")
  v3_shape(person[[2L]], c(code = NA_character_, codeSystem = "2.16.840.1.113883.5.1"))
  gender <- xml2::xml_attr(person[[2L]], "code")
  if (!gender %in% c("M", "F")) v3_error("unsupported_gender")
  v3_shape(person[[3L]], c(value = NA_character_))
  birth <- xml2::xml_attr(person[[3L]], "value")
  if (!grepl("^(19|20)[0-9]{6}\\z", birth, perl = TRUE))
    v3_error("invalid_birth_date")
  date <- tryCatch(as.Date(birth, format = "%Y%m%d"), error = function(e) NA)
  if (is.na(date) || !identical(format(date, "%Y%m%d"), birth))
    v3_error("invalid_birth_date")

  # The mandatory provider and custodian are deliberately fixed demo entities.
  # Their semantics are not converted into FHIR Organization or Provenance.
  org <- v3_shape(p[[4L]], c(classCode = "ORG", determinerCode = "INSTANCE"),
                  c("id", "name", "telecom"))
  v3_shape(org[[1L]], c(root = "2.999.1"))
  v3_fixed_text(org[[2L]], "Demo Organization")
  v3_shape(org[[3L]], c(value = "tel:+1-202-555-0100"))
  assigned <- v3_shape(r[[4L]], c(typeCode = "CST"), "assignedEntity")[[1L]]
  custodian <- v3_shape(assigned, c(classCode = "ASSIGNED"), c("id", "assignedOrganization"))
  v3_shape(custodian[[1L]], c(root = "2.999.1"))
  assigned_org <- v3_shape(custodian[[2L]], c(classCode = "ORG", determinerCode = "INSTANCE"),
                          "name")[[1L]]
  v3_fixed_text(assigned_org, "Demo Organization")

  # Do not derive a FHIR logical id from an MRN or match registry records.
  # Registry state/transport/provider details remain opaque source metadata.
  resource <- list(resourceType = "Patient",
    identifier = list(list(system = "urn:oid:2.999.1", value = ident)),
    name = list(list(family = family, given = list(given))),
    gender = if (gender == "M") "male" else "female",
    birthDate = format(date, "%Y-%m-%d"))
  hash <- digest::digest(document, algo = "sha256", serialize = FALSE)
  original <- jsonlite::base64_enc(document)
  if (!identical(jsonlite::base64_dec(original), document)) v3_error("preservation_failure")
  list(target = target, source_interaction = "PRPA_IN201301UV02",
       mapping = "synthetic-iti44-add-v1",
       resource = resource,
       provenance = list(source_sha256 = hash, bytes = length(document),
                         source_xml_base64 = original, opaque = TRUE),
       ledger = list(mapped = c("patient.id.root+extension", "patientPerson.name.family+given",
                                "patientPerson.administrativeGenderCode", "patientPerson.birthTime"),
                     not_translated = c("transmission metadata", "registration state", "patient role status",
                       "provider organization", "custodian", "acknowledgement and registry actions"),
                     policy = "Original XML preserved locally; no conformance, clinical or lossless conversion claim."))
}
