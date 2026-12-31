# Separate historical Profile reader. Never treat DSTU1 as StructureDefinition.
dstu1_patient_hash <- "acaf66886c5b60409ce4fed5c8f0e4d8613c66283cc290cf5983c3184c25a819"
dstu1_patient_source <- "https://hl7.org/fhir/DSTU1/patient.profile.json"

dstu1_error <- function(code) {
  fail("Legacy synthetic DSTU1 Patient inspection rejected input.",
       "fhirbuild_dstu1_error", code=code)
}

dstu1_json <- function(bytes) {
  if (any(bytes==as.raw(0L))) dstu1_error("invalid_utf8")
  bom <- as.raw(c(239,187,191))
  if (length(bytes)>=3L && identical(bytes[1:3],bom)) bytes <- bytes[-(1:3)]
  if (!length(bytes) ||
      (length(bytes)>=3L && identical(bytes[1:3],bom))) dstu1_error("invalid_utf8")
  text <- rawToChar(bytes)
  if (is.na(iconv(text,from="UTF-8",to="UTF-8",sub=NA_character_)) ||
      !startsWith(trimws(text),"{")) dstu1_error("invalid_json_literal")
  out <- tryCatch(jsonlite::parse_json(text,simplifyVector=FALSE),
                  error=function(e) dstu1_error("invalid_json_literal"))
  if (!is.list(out)||!is_named_unique(out)) dstu1_error("invalid_json_object")
  out
}

#' Inspect only a narrow synthetic DSTU1 Patient payload against original Profile.
inspect_dstu1_patient <- function(payload, profile, synthetic_id,
                                  version="0.0.82") {
  if (!identical(version,"0.0.82")) dstu1_error("unsupported_version")
  if (!is_scalar_text(synthetic_id) ||
      !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$",synthetic_id))
    dstu1_error("synthetic_scope")
  if (!requireNamespace("digest",quietly=TRUE)) dstu1_error("optional_dependency_unavailable")
  if (!is.raw(profile)||!length(profile)||length(profile)>4194304L)
    dstu1_error("invalid_profile_bytes")
  sha <- digest::digest(profile,algo="sha256",serialize=FALSE)
  if (!identical(sha,dstu1_patient_hash)) dstu1_error("profile_hash_mismatch")
  p <- dstu1_json(profile)
  # The archived Profile has no own version property. Release identity is
  # established by exact SHA of official DSTU1 URL, not invented metadata.
  if (!identical(p$resourceType,"Profile") || !identical(p$name,"patient") ||
      !identical(p$publisher,"FHIR Project") || !is.list(p$structure))
    dstu1_error("profile_identity")
  structure <- Filter(function(s) identical(s$type,"Patient"),p$structure)
  if (length(structure)!=1L||!is.list(structure[[1L]]$element))
    dstu1_error("profile_structure")
  elements <- Filter(function(e) is_scalar_text(e$path) &&
    startsWith(e$path,"Patient.") && !grepl(".",substring(e$path,9L),fixed=TRUE),
    structure[[1L]]$element)
  keys <- vapply(elements,function(e) substring(e$path,9L),character(1))
  if (!length(keys)||anyDuplicated(keys)) dstu1_error("profile_structure")
  defs <- stats::setNames(lapply(elements,function(e)e$definition),keys)
  if (!is.raw(payload)||!length(payload)||length(payload)>1048576L)
    dstu1_error("invalid_payload_bytes")
  x <- dstu1_json(payload)
  if (!identical(x$resourceType,"Patient")) dstu1_error("unsupported_resource")
  fields <- setdiff(names(x),"resourceType")
  if (!length(fields)||length(fields)>16L) dstu1_error("empty_or_oversize_payload")
  scope <- c("birthDate","active","deceasedBoolean","deceasedDateTime",
             "multipleBirthBoolean","multipleBirthInteger")
  counts <- stats::setNames(integer(length(defs)),names(defs))
  date_ok <- function(s) is_scalar_text(s)&&
    grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",s)&&
    isTRUE(tryCatch(identical(format(as.Date(s,format="%Y-%m-%d"),"%Y-%m-%d"),s),
                    error=function(e) FALSE))
  datetime_ok <- function(s) date_ok(s)||(is_scalar_text(s)&&
    grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]Z$",s)&&
    date_ok(substr(s,1L,10L)))
  types <- function(d) vapply(d$type,function(t)t$code,character(1))
  checks <- list()
  for (field in fields) {
    key <- field
    t <- NULL
    if (key %in% names(defs)&& !endsWith(key,"[x]")) {
      typ <- types(defs[[key]])
      if (length(typ)!=1L) dstu1_error("unsupported_legacy_type")
      t <- typ[[1L]]
    } else {
      for (k in names(defs)[endsWith(names(defs),"[x]")]) {
        st <- sub("\\[x\\]$","",k)
        ts <- types(defs[[k]])
        m <- match(field,paste0(st,vapply(ts,model_choice_name,character(1))))
        if (!is.na(m)) {key <- k;t <- ts[[m]];break}
      }
    }
    if (is.null(t)) dstu1_error("unknown_legacy_element")
    if (!field %in% scope) dstu1_error("unsupported_legacy_field")
    d <- defs[[key]]
    if (!identical(d$max,"1")) dstu1_error("unsupported_legacy_cardinality")
    counts[[key]] <- counts[[key]]+1L
    if (counts[[key]]>1L) dstu1_error("choice_cardinality")
    v <- x[[field]]
    good <- switch(t,boolean=is.logical(v)&&length(v)==1L&&!is.na(v),
      dateTime=datetime_ok(v),
      integer=is.numeric(v)&&length(v)==1L&&!is.na(v)&&is.finite(v)&&
        v==floor(v)&&v>=-2147483648&&v<=2147483647,
      FALSE)
    if (!isTRUE(good)) dstu1_error("invalid_legacy_primitive")
    checks[[length(checks)+1L]] <- data.frame(
      field=field,legacy_path=paste0("Patient.",key),type=t,
      min=as.integer(d$min),max=d$max,stringsAsFactors=FALSE)
  }
  for (key in names(defs)) {
    d <- defs[[key]]
    if (counts[[key]]<as.integer(d$min) ||
        (d$max!="*"&&counts[[key]]>as.integer(d$max))) dstu1_error("cardinality")
  }
  list(version=version,profile_kind="Profile",profile_source=dstu1_patient_source,
       profile_sha256=sha,payload_sha256=digest::digest(payload,algo="sha256",serialize=FALSE),
       synthetic_id=synthetic_id,accepted=TRUE,fields=do.call(rbind,checks),
       not_evaluated=c("full historical serialization","complex datatypes",
         "narrative","terminology","invariants","clinical conformance"),
       scope="synthetic legacy primitive subset inspection; not construction or validation")
}
