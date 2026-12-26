# Explicit structural assembler using shared model metadata, not a FHIR validator.
assembly_error <- function(code, path) {
  fail("Synthetic structural assembly rejected the resource.",
       "fhirbuild_assembly_error", code = code, path = path)
}
assembly_object <- function(x) is.list(x) && length(x) > 0L &&
  !is.null(names(x)) && !anyNA(names(x)) && !anyDuplicated(names(x)) &&
  all(nzchar(names(x)))

assembly_codes <- function(version, path) {
  switch(path,
    "Patient.gender" = c("male","female","other","unknown"),
    "Observation.status" = switch(version,
      "1.0.2"=c("registered","preliminary","final","amended","cancelled","entered-in-error","unknown"),
      "3.0.2"=c("registered","preliminary","final","amended","corrected","cancelled","entered-in-error","unknown"),
      "4.3.0"=c("registered","preliminary","final","amended","corrected","cancelled","entered-in-error","unknown"),
      "6.0.0-snapshot1"=c("registered","in-process","specimen-in-process","preliminary","final","amended","corrected","appended","cancelled","entered-in-error","unknown","cannot-be-obtained"),
      c("registered","preliminary","final","amended","corrected","cancelled","entered-in-error","unknown")),
    "Immunization.status" = c("completed","entered-in-error","not-done"),
    "DiagnosticReport.status" = c("registered","partial","preliminary","final",
      "amended","corrected","appended","cancelled","entered-in-error","unknown",
      if (version=="5.0.0") "modified"),
    "Encounter.status" = if (version=="4.0.1")
      c("planned","arrived","triaged","in-progress","onleave","finished",
        "cancelled","entered-in-error","unknown") else
      c("planned","in-progress","on-hold","discharged","completed","cancelled",
        "discontinued","entered-in-error","unknown"),
    NULL)
}

# Narrow additional-release field gates, independent of the R4/R5 resource
# allowance. The exact snapshot still determines whether each field exists
# and its type/cardinality; no legacy Reference or complex shape inference.
assembly_additional_fields <- function(version, type) {
  if (type=="Patient") return(c("id","active","gender","birthDate"))
  base <- c("id","status","code","valueString")
  switch(version,
    "1.0.2"=c(base,"comments"),
    "3.0.2"=c(base,"comment","valueBoolean","valueInteger"),
    "4.3.0"=c(base,"valueBoolean","valueInteger"),
    "6.0.0-snapshot1"=c(base,"valueBoolean","valueInteger","organizer","statusReason"),
    character())
}

#' Assemble a bounded, explicit synthetic FHIR structural subset.
build_structural <- function(model, resource, strict = TRUE) {
  if (!is.logical(strict) || length(strict)!=1L || is.na(strict))
    assembly_error("invalid_mode", "resource")
  if (!inherits(model, "fhirbuild_core_model") ||
      !model$version %in% c("1.0.2","3.0.2","4.0.1","4.3.0","5.0.0","6.0.0-snapshot1"))
    assembly_error("unsupported_version", "resource")
  additional <- !model$version %in% c("4.0.1","5.0.0")
  diagnostics <- list()
  add <- function(path, check, status, reason) {
    diagnostics[[length(diagnostics)+1L]] <<- data.frame(
      path=path, check=check, status=status, reason=reason, stringsAsFactors=FALSE)
  }
  stop_at <- function(code,path) assembly_error(code,path)
  construct <- function() {
    x <- resource
    if (is.character(x)) {
      if (!is_scalar_text(x) || nchar(x,type="bytes") > 1048576L ||
          !startsWith(trimws(x),"{")) stop_at("invalid_json_literal","resource")
      x <- tryCatch(jsonlite::parse_json(x,simplifyVector=FALSE),
                    error=function(e) stop_at("invalid_json_literal","resource"))
    }
    if (!assembly_object(x)) stop_at("invalid_object","resource")
    type <- x[["resourceType"]]
    if (!is_scalar_text(type) ||
        !type %in% c("Patient","Observation","Encounter","Immunization","Organization","DiagnosticReport"))
      stop_at("unsupported_resource","resourceType")
    if (additional && !type %in% c("Patient","Observation"))
      stop_at("unsupported_release_resource","resourceType")
    if (!is_scalar_text(x[["id"]]) ||
        !grepl("^DEMO-[A-Za-z0-9.-]{1,59}$",x[["id"]]))
      stop_at("synthetic_scope",paste0(type,".id"))
    info <- build_core_elements(model,type)
    el <- info$elements
    allowed_resources <- build_core_catalog(model)
    allowed_resources <- allowed_resources$resource_type[!allowed_resources$abstract]
    nodes <- 0L
    tick <- function(path,depth) {
      nodes <<- nodes+1L
      if (nodes>4096L || depth>12L) stop_at("structure_limit",path)
    }
    # This primitive adapter is intentionally narrower than FHIR lexical
    # grammar: full Gregorian dates, and UTC whole-second dateTime when timed.
    date_ok <- function(s) is_scalar_text(s) &&
      grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$",s) &&
      isTRUE(tryCatch(identical(format(as.Date(s,format="%Y-%m-%d"),"%Y-%m-%d"),s),
                      error=function(e) FALSE))
    datetime_ok <- function(s) date_ok(s) || (is_scalar_text(s) &&
      grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9]Z$",s) &&
      date_ok(substr(s,1L,10L)))
    scalar <- function(v) is_scalar_text(v) && nchar(v,type="bytes")<=65536L &&
      !grepl("[[:cntrl:]]",v)
    primitive <- function(v,t,path) {
      valid <- switch(t,
        id=scalar(v)&&grepl("^[A-Za-z0-9.-]{1,64}$",v),
        string=scalar(v),
        code=scalar(v)&&!grepl("^ | $|  |[\r\n\t]",v),
        uri=scalar(v)&&grepl("^(https?://[^[:space:]]+|urn:[^[:space:]]+)$",v),
        boolean=is.logical(v)&&length(v)==1L&&!is.na(v),
        integer=is.numeric(v)&&length(v)==1L&&!is.na(v)&&is.finite(v)&&
          v==floor(v)&&v>=-2147483648&&v<=2147483647,
        positiveInt=is.numeric(v)&&length(v)==1L&&!is.na(v)&&is.finite(v)&&
          v==floor(v)&&v>0&&v<=2147483647,
        unsignedInt=is.numeric(v)&&length(v)==1L&&!is.na(v)&&is.finite(v)&&
          v==floor(v)&&v>=0&&v<=2147483647,
        decimal=is.numeric(v)&&length(v)==1L&&!is.na(v)&&is.finite(v),
        date=date_ok(v), dateTime=datetime_ok(v),
        return(FALSE))
      if (!isTRUE(valid)) stop_at("invalid_primitive",path)
      if (t=="decimal") add(path,"precision","not_evaluated","R numeric lexical precision not guaranteed")
      TRUE
    }
    # Strict explicit datatype subset; unknown fields/extensions never dropped.
    # Datatype schema constraints beyond these shapes are not evaluated.
    complex <- function(v,t,path,targets,depth) {
      tick(path,depth)
      specs <- switch(t,
        Coding=c(system="uri",code="code",display="string"),
        CodeableConcept=c(text="string",coding="*Coding"),
        HumanName=c(family="string",given="*string",text="string"),
        Identifier=c(system="uri",value="string"),
        Quantity=c(value="decimal",unit="string",system="uri",code="code"),
        Period=c(start="dateTime",end="dateTime"),
        Reference=c(reference="string",display="string"),
        NULL)
      if (is.null(specs)) return(FALSE)
      if (additional && (t!="CodeableConcept" || !identical(names(v),"text")))
        stop_at("unsupported_release_datatype",path)
      if (!assembly_object(v) || any(!names(v) %in% names(specs)))
        stop_at("unsupported_datatype_field",path)
      required <- switch(t,Coding=c("system","code"),Identifier=c("system","value"),
                         Quantity="value",Reference="reference",character())
      if (!all(required %in% names(v))) stop_at("missing_datatype_member",path)
      for (n in names(v)) {
        field <- paste0(path,".",n); sub <- specs[[n]]
        if (startsWith(sub,"*")) {
          val <- v[[n]]
          if (!is.list(val) || !is.null(names(val)) || !length(val)||length(val)>100L)
            stop_at("array_cardinality",field)
          for (item in val) check_value(item,substring(sub,2L),field,character(),depth+1L)
        } else check_value(v[[n]],sub,field,character(),depth+1L)
      }
      if (t=="Reference") {
        ref <- v$reference
        if (!grepl("^[A-Z][A-Za-z0-9]*/DEMO-[A-Za-z0-9.-]{1,59}$",ref))
          stop_at("unsupported_reference",path)
        target <- sub("/.*$","",ref)
        base <- "http://hl7.org/fhir/StructureDefinition/"
        if (!length(targets) || any(!startsWith(targets,base)))
          stop_at("unsupported_reference_profile",path)
        admissible <- substring(targets,nchar(base)+1L)
        if (!target %in% allowed_resources ||
            !("Resource" %in% admissible || target %in% admissible))
          stop_at("reference_target_mismatch",path)
        add(path,"reference_resolution","not_evaluated","relative target type checked; no target resource graph or server lookup")
      }
      add(path,"datatype_constraints","not_evaluated",paste(t,"explicit shape subset only"))
      TRUE
    }
    check_value <- function(v,t,path,targets,depth) {
      tick(path,depth)
      if (primitive(v,t,path)) return(invisible(TRUE))
      if (t=="BackboneElement") {
        walk(v,path,depth+1L)
        return(invisible(TRUE))
      }
      if (complex(v,t,path,targets,depth+1L)) return(invisible(TRUE))
      stop_at("unsupported_type",path)
    }
    walk <- function(obj,parent,depth) {
      tick(parent,depth)
      if (!assembly_object(obj)) stop_at("invalid_object",parent)
      # Direct paths of the exact shared base snapshot; slices fail closed.
      prefix <- paste0(parent,".")
      d <- el[startsWith(el$path,prefix) &
                  !grepl(".",substring(el$path,nchar(prefix)+1L),fixed=TRUE),,drop=FALSE]
      keys <- substring(d$path,nchar(prefix)+1L)
      if (!length(keys) || anyDuplicated(keys) || any(!is.na(d$slice_name)))
        stop_at("unsupported_snapshot_branch",parent)
      occurrences <- integer(nrow(d))
      for (key in names(obj)) {
        # Resolve fixed names or explicit concrete JSON name of a choice.
        match_i <- which(!d$choice & keys==key)
        dt <- NULL
        if (length(match_i)==1L) {
          ts <- model_types(list(type=d$type_details[[match_i]]))
          if (length(ts)!=1L) stop_at("unsupported_type",paste0(parent,".",key))
          dt <- ts[[1L]]
        } else {
          for (i in which(d$choice)) {
            ts <- model_types(list(type=d$type_details[[i]]))
            opts <- paste0(sub("\\[x\\]$","",keys[[i]]),
                           vapply(ts,model_choice_name,character(1)))
            j <- match(key,opts)
            if (!is.na(j)) {match_i <- i;dt <- ts[[j]];break}
          }
        }
        path <- paste0(parent,".",key)
        if (length(match_i)!=1L || is.null(dt)) stop_at("unknown_element",parent)
        i <- match_i
        if (additional && !key %in% assembly_additional_fields(model$version,type))
          stop_at("unsupported_release_field",d$path[[i]])
        # Choice exclusivity checked across all concrete JSON alternatives.
        if (occurrences[[i]]>0L && d$max[[i]]=="1") stop_at("choice_cardinality",d$path[[i]])
        if (d$max[[i]]=="0") stop_at("forbidden_element",path)
        ts <- model_types(list(type=d$type_details[[i]]))
        target <- unlist(d$target_profiles[[i]][match(dt,ts)],use.names=FALSE)
        val <- obj[[key]]
        if (d$max[[i]]=="1") values <- list(val) else {
          if (!is.list(val)||!is.null(names(val))||!length(val)||length(val)>100L)
            stop_at("array_cardinality",path)
          values <- val
        }
        occurrences[[i]] <- occurrences[[i]]+length(values)
        for (one in values) {
          check_value(one,dt,d$path[[i]],target,depth+1L)
          if (dt=="code") {
            codes <- assembly_codes(model$version,d$path[[i]])
            if (is.null(codes)) add(path,"terminology","not_evaluated","no explicit local code gate")
            else if (!one %in% codes) stop_at("code_not_allowed",path)
            else add(path,"explicit_code_gate","checked","small version-specific status/gender set")
          }
        }
      }
      for (i in seq_len(nrow(d))) {
        if (occurrences[[i]]<d$min[[i]] ||
            (d$max[[i]]!="*"&&occurrences[[i]]>as.integer(d$max[[i]])))
          stop_at("cardinality",d$path[[i]])
      }
    }
    walk(x[setdiff(names(x),"resourceType")],type,0L)
    if (additional) add(type,"release_scope","not_evaluated",
      "additional-release Patient/Observation field subset only")
    if (identical(model$version,"6.0.0-snapshot1"))
      add(type,"release_stability","experimental","R6 ballot snapshot; not stable specification")
    add(type,"FHIRPath_invariants","not_evaluated","no invariant engine")
    add(type,"terminology","not_evaluated","local explicit code gates only; no complete ValueSet or terminology validation")
    add(type,"profiles","not_evaluated","base element structure only; no profile or clinical validation")
    list(version=model$version,model_manifest=model$manifest_fingerprint,
         scope="limited synthetic structural assembly; not FHIR validation",
         accepted=TRUE,resource=x,diagnostics=do.call(rbind,diagnostics))
  }
  if (strict) return(construct())
  tryCatch(construct(), fhirbuild_assembly_error=function(e) {
    add(e$path,"structural","rejected",e$code)
    list(version=model$version,model_manifest=model$manifest_fingerprint,
      scope="limited synthetic structural assembly; no partial resource",
      accepted=FALSE,resource=NULL,diagnostics=do.call(rbind,diagnostics))
  })
}
