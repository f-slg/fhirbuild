# A deliberately bounded, explicitly reviewed R4/R5 semantic copy lane.
# No automatic mapping based on an unchanged path or schema comparison.

semantic_rules <- function(type) {
  dataset <- if (identical(type, "Patient")) {
    c(id="id",identifier="Identifier",active="boolean",name="HumanName",
      gender="code",birthDate="date")
  } else if (identical(type, "Observation")) {
    c(id="id",identifier="Identifier",status="code",code="CodeableConcept",
      subject="Reference",effectiveDateTime="dateTime",valueString="string",
      valueBoolean="boolean",valueInteger="integer",valueQuantity="Quantity",
      valueCodeableConcept="CodeableConcept")
  } else character()
  fields <- names(dataset)
  path <- fields
  path[startsWith(fields,"value") & type=="Observation"] <- "value[x]"
  path[fields=="effectiveDateTime"] <- "effective[x]"
  evidence <- if (identical(type,"Patient"))
    "https://hl7.org/fhir/uv/xver-r4.r5/0.1.0/ConceptMap-R4-Patient-element-map-to-R5.html" else
    "https://hl7.org/fhir/uv/xver-r4.r5/0.1.0/ConceptMap-R4-Observation-element-map-to-R5.html"
  data.frame(field=fields,path=paste0(type,".",path),datatype=unname(dataset),
    evidence=ifelse(fields=="id","https://hl7.org/fhir/R4/resource.html",evidence),
    stringsAsFactors=FALSE)
}

semantic_safe_field <- function(x) {
  if (is.character(x)&&length(x)==1L&&!is.na(x)&&
      grepl("^[A-Za-z][A-Za-z0-9]{0,63}\\z",x,perl=TRUE)) x else "<unknown-member>"
}

semantic_json_names_unique <- function(x, depth = 1L) {
  if (!is.list(x)) return(TRUE)
  if (depth>32L || (!is.null(names(x)) && anyDuplicated(names(x)))) return(FALSE)
  all(vapply(x,semantic_json_names_unique,logical(1),depth=depth+1L))
}

# Numeric tokens outside quoted JSON strings. A successful JSON syntax
# check precedes this scan. Supported subset has exactly one numeric token
# iff valueInteger or valueQuantity is present (no other numeric fields).
semantic_number_tokens <- function(text) {
  pattern <- '"(?:[^"\\\\]|\\\\.)*"(*SKIP)(*F)|-?(?:0|[1-9][0-9]*)(?:\\.[0-9]+)?(?:[eE][+-]?[0-9]+)?'
  regmatches(text,gregexpr(pattern,text,perl=TRUE))[[1L]]
}

#' Review a narrow synthetic Patient or Observation R4/R5 semantic conversion
#'
#' Exact input JSON wire is returned only when every supplied field belongs to
#' a separately reviewed equivalent subset and both exact shared base model
#' handles pass the structural gate. No general FHIR converter is claimed.
#'
#' @param resource_json Literal single JSON object, UTF-8 character scalar or
#'   raw bytes, no file or URL interpretation, at most 1 MiB.
#' @param source_model,target_model Exact shared build_core_model() handles.
#' @param from_version,to_version Explicit opposite versions "4.0.1"/"5.0.0".
#' @param source_scope,target_scope Explicit equal local source namespaces;
#'   rebasing and reference resolution are not supported.
#' @param strict TRUE raises fhirbuild_semantic_error with a result ledger for
#'   refusal; FALSE returns the rejected result. Neither emits a partial resource.
#' @return List with accepted, resource_json (unchanged wire or NULL), source
#'   and target fingerprints, exact model provenance, and loss_ledger. No
#'   parsed R numeric resource is returned.
#' @export
build_semantic_r4_r5 <- function(resource_json, source_model, target_model,
                                 from_version, to_version, source_scope,
                                 target_scope = source_scope, strict = TRUE) {
  if (!is.logical(strict)||length(strict)!=1L||is.na(strict))
    fail("Invalid semantic conversion strict mode.","fhirbuild_semantic_error")
  ledger <- list()
  source_hash <- NA_character_
  scope_keys <- NULL
  source_fingerprint <- target_fingerprint <- NA_character_
  type <- NA_character_
  text <- NULL
  add <- function(path,status,reason,model_status="not_checked",evidence="") {
    ledger[[length(ledger)+1L]] <<- data.frame(path=path,status=status,reason=reason,
      model_status=model_status,evidence=evidence,stringsAsFactors=FALSE)
  }
  blocked <- function() any(vapply(ledger,function(x)x$status %in% c("blocked","unmapped"),logical(1)))
  abort <- function(path,reason,status="blocked",model_status="not_checked") {
    add(path,status,reason,model_status)
    FALSE
  }
  finish <- function(ok) {
    l <- if(length(ledger)) do.call(rbind,ledger) else
      data.frame(path=character(),status=character(),reason=character(),model_status=character(),
                 evidence=character(),stringsAsFactors=FALSE)
    l$status[l$status=="eligible"] <- if(ok)"preserved" else "not_emitted"
    result <- list(contract="fhirbuild-semantic-r4-r5-subset/1",accepted=ok,
      resource_type=type,from_version=from_version,to_version=to_version,
      source_scope=source_scope,target_scope=target_scope,
      source_wire_fingerprint=source_hash,target_wire_fingerprint=if(ok)source_hash else NA_character_,
      source_model_manifest=source_fingerprint,target_model_manifest=target_fingerprint,
      scoped_identity=if(ok)scope_keys else NULL,resource_json=if(ok)text else NULL,
      loss_ledger=l,clinical_equivalence_established=FALSE,
      reference_resolution="not_performed",terminology_conversion="not_performed",
      scope="synthetic reviewed equivalent field subset; exact wire only; not a FHIR validator or general converter")
    if(!ok && strict) fail("Bounded semantic conversion rejected; no resource emitted.",
      "fhirbuild_semantic_error",result=result)
    result
  }
  inspect <- function() {
    if (!is_scalar_text(from_version)||!is_scalar_text(to_version)||
        !setequal(c(from_version,to_version),c("4.0.1","5.0.0")))
      return(abort("version","explicit_opposite_R4_R5_required"))
    if (!is_scalar_text(source_scope)||!is_scalar_text(target_scope)||
        !grepl("^[A-Za-z][A-Za-z0-9._-]{0,63}\\z",source_scope,perl=TRUE)||
        !identical(source_scope,target_scope))
      return(abort("scope","same_explicit_source_scope_required"))
    if (!inherits(source_model,"fhirbuild_core_model")||
        !inherits(target_model,"fhirbuild_core_model")||
        !identical(source_model$version,from_version)||
        !identical(target_model$version,to_version))
      return(abort("model","version_handle_mismatch"))
    ok_handles <- tryCatch({
      build_core_catalog(source_model);build_core_catalog(target_model);TRUE
    },error=function(e)FALSE)
    if(!ok_handles) return(abort("model","invalid_exact_model_contract"))
    source_fingerprint <<- source_model$manifest_fingerprint
    target_fingerprint <<- target_model$manifest_fingerprint
    if (is.raw(resource_json)) {
      bytes <- resource_json
    } else if (is_scalar_text(resource_json)&&Encoding(resource_json)!="bytes") {
      candidate <- enc2utf8(resource_json)
      if(!validUTF8(candidate)) return(abort("resource","invalid_utf8"))
      if(nchar(candidate,type="bytes")>1048576L) return(abort("resource","wire_byte_limit"))
      bytes <- charToRaw(candidate)
    } else return(abort("resource","literal_UTF8_JSON_required"))
    if(!length(bytes)||length(bytes)>1048576L) return(abort("resource","wire_byte_limit"))
    source_hash <<- fhircore::core_wire_fingerprint(bytes)
    if(any(bytes==as.raw(0L))) return(abort("resource","raw_NUL"))
    wire <- rawToChar(bytes)
    Encoding(wire) <- "UTF-8"
    text <<- wire
    if(!validUTF8(text)) return(abort("resource","invalid_utf8"))
    if(!startsWith(trimws(text),"{")) return(abort("resource","literal_resource_object_required"))
    occ <- gregexpr("\\\\+u0000",text,perl=TRUE,useBytes=TRUE)[[1L]]
    if(any(occ>0L&(attr(occ,"match.length")-5L)%%2L==1L))
      return(abort("resource","escaped_NUL"))
    x <- tryCatch(withCallingHandlers({
      if(!isTRUE(jsonlite::validate(text))) stop("invalid")
      jsonlite::parse_json(text,simplifyVector=FALSE)
    },warning=function(w)stop("invalid")),error=function(e)NULL)
    if(!assembly_object(x)) return(abort("resource","invalid_literal_or_duplicate_member"))
    if(!semantic_json_names_unique(x)) return(abort("resource","duplicate_member_or_depth_limit"))
    if(!is_scalar_text(x[["resourceType",exact=TRUE]]) ||
       !x[["resourceType",exact=TRUE]] %in% c("Patient","Observation"))
      return(abort("resourceType","unsupported_resource"))
    type <<- x[["resourceType",exact=TRUE]]
    if(!is_scalar_text(x[["id",exact=TRUE]])||
       !grepl("^DEMO-[A-Za-z0-9.-]{1,59}\\z",x[["id",exact=TRUE]],perl=TRUE))
      return(abort(paste0(type,".id"),"synthetic_id_required"))
    delta <- tryCatch({
      build_core_elements(source_model,type)
      build_core_elements(target_model,type)
      fhircore::core_model_diff(source_model$handle,target_model$handle,type)
    },error=function(e)NULL)
    if(is.null(delta)||!identical(delta$mapping_inferred,FALSE))
      return(abort("model","exact_diff_unavailable"))
    rules <- semantic_rules(type)
    # Only reviewed equivalences may pass. A structural diff provides
    # corroboration (not mapping inference), including concrete datatype
    # membership in jointly supported choice and target metadata.
    for(n in setdiff(names(x),"resourceType")) {
      i <- match(n,rules$field)
      if(is.na(i)) {
        p <- paste0(type,".",semantic_safe_field(n))
        d <- delta$changes[delta$changes$path==p & is.na(delta$changes$slice_name),,drop=FALSE]
        kind <- if(n %in% c("valueAttachment","valueReference")) "unreviewed_value_choice" else
          if(nrow(d)==1L && identical(d$status,"removed")) "removed_in_target" else
          if(nrow(d)==1L && identical(d$status,"ambiguous")) "ambiguous_model_field" else
          if(nrow(d)==1L) "not_in_reviewed_subset" else "unknown_or_unreviewed_field"
        add(p,"unmapped",kind,if(nrow(d)==1L)d$status else "unreviewed")
        next
      }
      p <- rules$path[[i]]
      d <- delta$changes[delta$changes$path==p & is.na(delta$changes$slice_name),,drop=FALSE]
      if(nrow(d)!=1L || is.na(d$left_index)||is.na(d$right_index)||
         !d$status %in% c("unchanged","changed")||
         !identical(d$left_min,d$right_min)||!identical(d$left_max,d$right_max)||
         !identical(d$left_choice,d$right_choice)) {
        add(paste0(type,".",n),"blocked","unmatched_or_changed_cardinality")
        next
      }
      a <- delta$left_elements$type_details[[d$left_index]]
      b <- delta$right_elements$type_details[[d$right_index]]
      dt <- rules$datatype[[i]]
      left_types <- unname(model_types(list(type=a)))
      right_types <- unname(model_types(list(type=b)))
      # Exact inherited Resource.id compiler representation differs:
      # R4 StructureDefinition declares FHIRPath System.String with FHIR
      # type string, R5 declares the same system type with FHIR type id.
      # This is the ONLY explicit unlike-type rule. The Resource logical-id
      # semantics, regex, same scope and both structural gates still apply.
      reviewed_id <- n=="id" && identical(p,paste0(type,".id")) && dt=="id" &&
        identical(left_types,if(from_version=="4.0.1")"string" else "id") &&
        identical(right_types,if(to_version=="4.0.1")"string" else "id") &&
        grepl("^DEMO-[A-Za-z0-9.-]{1,59}\\z",x[[n]],perl=TRUE)
      if(!reviewed_id && (!dt %in% left_types || !dt %in% right_types)) {
        add(paste0(type,".",n),"blocked","datatype_not_shared",d$status)
        next
      }
      reason <- if(reviewed_id)"reviewed_resource_id_string_id_wire_copy" else "explicit_reviewed_identity_copy"
      add(paste0(type,".",n),"eligible",reason,d$status,rules$evidence[[i]])
    }
    if(blocked()) return(FALSE)
    # Check the explicit datatype subset independently of the generic model
    # assembler: no extensions/comparators or terminology/identifier changes.
    allowed <- list(Identifier=c("system","value"),HumanName=c("family","given","text"),
      CodeableConcept="text",Reference="reference",
      Quantity=c("value","unit","system","code"))
    for(n in intersect(names(x),rules$field)) {
      dt <- rules$datatype[match(n,rules$field)]
      if(!dt %in% names(allowed)) next
      values <- if(dt %in% c("Identifier","HumanName")) x[[n]] else list(x[[n]])
      if(!is.list(values)||!length(values)||!is.null(names(values))) {
        add(paste0(type,".",n),"blocked","invalid_datatype_shape");next
      }
      for(v in values) {
        if(!assembly_object(v)) {
          add(paste0(type,".",n),"blocked","invalid_datatype_shape");next
        }
        for(f in setdiff(names(v),allowed[[dt]])) add(paste0(type,".",n,".",semantic_safe_field(f)),
          "unmapped","unreviewed_datatype_member")
        if(dt=="Quantity" && "code" %in% names(v) && !"system" %in% names(v))
          add(paste0(type,".",n,".code"),"blocked","quantity_code_requires_system")
        if(dt=="Reference" && (!is_scalar_text(v$reference) ||
                  !grepl("^Patient/DEMO-[A-Za-z0-9.-]{1,59}\\z",v$reference,perl=TRUE)))
          add(paste0(type,".",n,".reference"),"blocked","only_relative_synthetic_Patient_reference")
        if(dt=="CodeableConcept" && !identical(names(v),"text"))
          add(paste0(type,".",n),"blocked","only_text_codeable_concept")
      }
    }
    if(blocked()) return(FALSE)
    # Both published releases share these code meanings; no recoding.
    if(type=="Patient" && "gender" %in% names(x) &&
       (!is_scalar_text(x$gender)||!x$gender %in% c("male","female","other","unknown")))
      return(abort("Patient.gender","unreviewed_administrative_gender"))
    if(type=="Observation" && (!is_scalar_text(x$status)||
       !x$status %in% c("registered","preliminary","final","amended","corrected","cancelled","entered-in-error","unknown")))
      return(abort("Observation.status","unreviewed_status_code"))
    numbers <- semantic_number_tokens(text)
    if("valueInteger" %in% names(x)) {
      if(length(numbers)!=1L||!grepl("^-?(0|[1-9][0-9]*)\\z",numbers,perl=TRUE))
        return(abort("Observation.valueInteger","integer_lexical_subset"))
    } else if("valueQuantity" %in% names(x)) {
      if(length(numbers)!=1L||
         !grepl("^-?(0|[1-9][0-9]*)(\\.[0-9]+)?\\z",numbers,perl=TRUE)||
         nchar(gsub("[^0-9]","",numbers))>40L)
        return(abort("Observation.valueQuantity.value","decimal_lexical_subset"))
    } else if(length(numbers)) return(abort(paste0(type,".resource"),"unmapped_numeric_token"))
    for(model in list(source_model,target_model)) {
      assembled <- tryCatch(build_structural(model,x,strict=FALSE),error=function(e)NULL)
      if(is.null(assembled)||!isTRUE(assembled$accepted)) {
        diag <- if(!is.null(assembled)) assembled$diagnostics else NULL
        rejected <- if(is.data.frame(diag)) diag[diag$status=="rejected",,drop=FALSE] else NULL
        if(is.data.frame(rejected)&&nrow(rejected)) {
          # Structural reason codes are fixed and paths describe base fields.
          for(i in seq_len(nrow(rejected))) add(rejected$path[[i]],"blocked",
            paste0("structural_",rejected$reason[[i]],"_",model$version))
        } else add("model","blocked","structural_gate_unavailable")
      }
    }
    if(blocked()) return(FALSE)
    identity <- tryCatch(list(
      source=fhircore::core_scoped_identity_ledger(list(x),source_scope,from_version)$logical_key[[1L]],
      target=fhircore::core_scoped_identity_ledger(list(x),target_scope,to_version)$logical_key[[1L]]
    ),error=function(e)NULL)
    if(is.null(identity)) return(abort("identity","scoped_identity_contract_failed"))
    scope_keys <<- identity
    TRUE
  }
  ok <- tryCatch(isTRUE(inspect()),error=function(e) {
    add("resource","blocked","semantic_or_model_gate_error")
    FALSE
  })
  finish(ok)
}
