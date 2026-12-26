# QA-only executable wrapper. Not exported; not a package runtime API.
# Exact local schema closure and offline process boundary supplied by QA workflow.
cda_schema_archive_qa <- function(document, schema_root="/tmp/cda-qa") {
  fail <- function(code) stop(structure(list(message="CDA XSD QA refused input",call=NULL,code=code),
    class=c("cda_xsd_qa_error","error","condition")))
  if (!identical(schema_root,"/tmp/cda-qa")) fail("schema_root")
  if (!is.raw(document) || !length(document) || length(document)>1048576L ||
      any(document==as.raw(0L))) fail("input_type_or_limit")
  txt <- tryCatch(rawToChar(document),error=function(e) fail("encoding"))
  if (is.na(iconv(txt,from="UTF-8",to="UTF-8",sub=NA_character_))) fail("encoding")
  Encoding(txt)<-"UTF-8"
  if (grepl("<!",txt,fixed=TRUE)) fail("markup_forbidden")
  # Narrow QA syntax accepts no declaration or exact fixture declaration.
  decl <- '<?xml version="1.0" encoding="UTF-8"?>'
  rem <- if(startsWith(txt,decl)) substring(txt,nchar(decl)+1L) else txt
  if (grepl("<?",rem,fixed=TRUE)) fail("processing_instruction_forbidden")
  pins <- c(
    "infrastructure/cda/CDA.xsd"="eedb18548c905534233252144dbc86d5aa64e22ff77aa8d25cc78e8d2a31afac",
    "infrastructure/cda/POCD_MT000040.xsd"="88e057edafa22ab7205c303e3cf1c09a5c899481601447e74dbc6d312b32599b",
    "processable/coreschemas/NarrativeBlock.xsd"="8f02813bd43e0e1f383543dc22da1880ab8d93868116ee511888241cb8ebdfac",
    "processable/coreschemas/datatypes-base.xsd"="0c7dd69c07d41e18b02ece1aaf8a7a49d7f41bf1c2fa2b09e0932dd9446a3826",
    "processable/coreschemas/datatypes.xsd"="e3ced45f77a48478e7db3b50cb753b50eb0f39fd2c3228e2faebde1945f6045f",
    "processable/coreschemas/voc.xsd"="22970695278df249ead5aacced0cdf9a77b731bd249d7f2234dd3f79511e4b6b")
  paths <- file.path(schema_root,names(pins))
  if (!all(file.exists(paths)) || !identical(normalizePath(paths),paths) ||
      any(file.info(paths)$isdir) || any(file.info(paths)$size>150000)) fail("schema_closed_pin")
  hashes <- unname(vapply(paths,function(p) digest::digest(file=p,algo="sha256"),""))
  if (!identical(hashes,unname(pins))) fail("schema_closed_pin")
  # The validated include graph is the fixed six-file local normative closure.
  xsd <- tryCatch(xml2::read_xml(paths[[1]],options="NONET"),error=function(e) fail("schema_parse"))
  doc <- tryCatch(suppressWarnings(xml2::read_xml(document,encoding="UTF-8",options="NONET")),error=function(e) fail("xml_parse"))
  nodes <- xml2::xml_find_all(doc,"//*")
  if (length(nodes)>10000L || any(nchar(gsub("[^/]","",xml2::xml_path(nodes)))>64L)) fail("node_depth")
  if (length(xml2::xml_find_all(doc,"//*[namespace-uri()='http://www.w3.org/2001/XInclude']"))) fail("xinclude_forbidden")
  # Do not permit caller schema location hints, even though xml_validate uses the supplied XSD.
  if (length(xml2::xml_find_all(doc,"//@*[namespace-uri()='http://www.w3.org/2001/XMLSchema-instance' and (local-name()='schemaLocation' or local-name()='noNamespaceSchemaLocation')]"))) fail("schema_hint_forbidden")
  verdict <- tryCatch(suppressWarnings(xml2::xml_validate(doc,xsd)),error=function(e) fail("schema_evaluation"))
  if (!isTRUE(verdict)) fail("schema_invalid")
  # ONLY now invoke the existing opaque public archive API; unchanged safety contract.
  a <- fhirbuild::build_cda_archive(document)
  list(archive=a, schema=list(base="CDA R2 original normative XSD",
    source_commit="e922fc35586fd2629f0c8a021080bca9ab424e18",pins=pins,
    input_sha256=a$source_sha256,valid=TRUE,clinical_validated=FALSE,signature_verified=FALSE))
}
