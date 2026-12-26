# Exact installed package and pinned official model handles, offline.
library(fhirbuild)
library(fhircore)
stopifnot(identical(as.character(packageVersion("fhirbuild")),"0.3.0.9000"),
          identical(as.character(packageVersion("fhircore")),"0.0.0.9000"),
          Sys.readlink("/proc/self/ns/net")!=Sys.getenv("QA_HOST_NETNS"),
          identical(system2("id","-u",stdout=TRUE),Sys.getenv("QA_EXPECT_UID")),
          Sys.getenv("QA_EXPECT_UID")!="0")
stopifnot(identical(Sys.getenv("FHIRBUILD_CORE_SHA"),"970ca940f6e3b1ba58de8722de98bbb8967b83da"))
r4 <- build_core_model(Sys.getenv("QA_R4_DIR"),"4.0.1",Sys.getenv("FHIRBUILD_CORE_SHA"))
r5 <- build_core_model(Sys.getenv("QA_R5_DIR"),"5.0.0",Sys.getenv("FHIRBUILD_CORE_SHA"))
cat("MODEL_PIN,",r4$version,",",r4$manifest_fingerprint,"\n",sep="")
cat("MODEL_PIN,",r5$version,",",r5$manifest_fingerprint,"\n",sep="")
conv <- function(text, a=r4,b=r5, from="4.0.1",to="5.0.0", strict=FALSE,
                 src="labA",dst=src) build_semantic_r4_r5(text,a,b,from,to,src,dst,strict=strict)
results <- character()
report <- function(label,status) {cat("SEMANTIC,",label,",",status,"\n",sep="");results <<- c(results,status)}
diagnostic <- function(text,label) {
 x <- tryCatch(jsonlite::parse_json(text,simplifyVector=FALSE),error=function(e)NULL)
 if(is.list(x)&&identical(x$resourceType,"Patient")) {
  delta <- fhircore::core_model_diff(r4$handle,r5$handle,"Patient")
  cols <- c("path","status","left_min","right_min","left_max","right_max","left_choice","right_choice")
  print(delta$changes[delta$changes$path %in% paste0("Patient.",setdiff(names(x),"resourceType")),cols],row.names=FALSE)
  cat("DEBUG_TOKEN_COUNT,",label,",",length(fhirbuild:::semantic_number_tokens(text)),"\n",sep="")
  print(build_structural(r4,x,strict=FALSE)$diagnostics,row.names=FALSE)
  print(build_structural(r5,x,strict=FALSE)$diagnostics,row.names=FALSE)
 }
}
checked <- function(label,fn) {
 e <- tryCatch({fn();NULL},error=identity)
 if(inherits(e,"error")) {cat("SEMANTIC_TEST_ERROR,",label,",",conditionMessage(e),"\n",sep="");report(label,"FAIL")}
}
roundtrip <- function(text,label) checked(label,function() {
  a <- conv(text)
  if(!a$accepted) {cat("SEMANTIC_DIAGNOSTIC,",label,",R4_to_R5\n",sep="");print(a$loss_ledger,row.names=FALSE);diagnostic(text,label)}
  stopifnot(a$accepted,identical(charToRaw(a$resource_json),charToRaw(enc2utf8(text))),
    identical(a$source_wire_fingerprint,core_wire_fingerprint(text)),
    identical(a$source_wire_fingerprint,a$target_wire_fingerprint),
    all(a$loss_ledger$status=="preserved"),
    any(a$loss_ledger$reason=="reviewed_resource_id_string_id_wire_copy"),
    !a$clinical_equivalence_established,
    !identical(a$scoped_identity$source,a$scoped_identity$target),
    identical(a$reference_resolution,"not_performed"))
  b <- conv(a$resource_json,r5,r4,"5.0.0","4.0.1")
  if(!b$accepted) {cat("SEMANTIC_DIAGNOSTIC,",label,",R5_to_R4\n",sep="");print(b$loss_ledger,row.names=FALSE)}
  stopifnot(b$accepted,identical(charToRaw(b$resource_json),charToRaw(enc2utf8(text))),
    identical(b$source_wire_fingerprint,a$source_wire_fingerprint),
    identical(a$scoped_identity$source,b$scoped_identity$target),
    all(b$loss_ledger$status=="preserved"),any(b$loss_ledger$reason=="reviewed_resource_id_string_id_wire_copy"))
  report(label,"PASS")
})
refuse <- function(text,label,expected,...){
 args <- list(...)
 checked(label,function(){
 x <- do.call(conv,c(list(text),args))
 if(x$accepted||!any(grepl(expected,x$loss_ledger$reason,fixed=TRUE))) {cat("SEMANTIC_DIAGNOSTIC,",label,",expected=",expected,"\n",sep="");print(x$loss_ledger,row.names=FALSE)}
 stopifnot(!x$accepted,is.null(x$resource_json),nrow(x$loss_ledger)>0L,
   any(grepl(expected,x$loss_ledger$reason,fixed=TRUE)),
   !any(x$loss_ledger$status=="preserved"))
 report(label,"PASS")
 invisible(x)
 })
}
p <- '{"resourceType":"Patient","id":"DEMO-P","identifier":[{"system":"https://example.invalid/id","value":"DEMO-001"}],"active":true,"name":[{"family":"Prueba-ñ","given":["Paciente","患者"]}],"gender":"unknown","birthDate":"2000-02-29"}'
roundtrip(p,"patient_identity_name_date")
o <- '{"resourceType":"Observation","id":"DEMO-O","identifier":[{"system":"https://example.invalid/observation","value":"DEMO-002"}],"status":"final","code":{"text":"Synthetic 1e999 measurement"},"subject":{"reference":"Patient/DEMO-P"},"effectiveDateTime":"2026-01-02T03:04:05Z","valueQuantity":{"value":9007199254740993.01,"unit":"synthetic units","system":"https://example.invalid/units","code":"qa"}}'
roundtrip(o,"observation_quantity_precision_reference_time")
roundtrip(sub("9007199254740993.01","12.50",o,fixed=TRUE),"observation_quantity_trailing_zero")
base <- '{"resourceType":"Observation","id":"DEMO-O","status":"final","code":{"text":"Synthetic"}'
for (v in c(',"valueString":"literal 1e999 \\"hello\\""',',"valueBoolean":true',
           ',"valueInteger":2147483647',',"valueCodeableConcept":{"text":"Synthetic result"}')) {
  roundtrip(paste0(base,v,"}"),paste0("choice_",if(grepl("valueString",v))"string" else
    if(grepl("valueBoolean",v))"boolean" else if(grepl("valueInteger",v))"integer" else "codeable"))
}
roundtrip(paste0(base,' ,"effectiveDateTime":"2026-01-02"}'),"effective_date_only")
refuse(p,"wrong_version_handle","version_handle_mismatch",a=r5,b=r4)
refuse(p,"scope_rebase_refusal","same_explicit_source_scope_required",dst="labB")
refuse(sub('"DEMO-P"','"real-id"',p,fixed=TRUE),"synthetic_id","synthetic_id_required")
refuse(sub('"unknown"','"nonstandard"',p,fixed=TRUE),"unreviewed_gender","unreviewed_administrative_gender")
refuse(sub('"2000-02-29"','"2001-02-29"',p,fixed=TRUE),"invalid_birth_date","structural_invalid_primitive")
refuse(sub('"2000-02-29"','"2000"',p,fixed=TRUE),"partial_date_outside_scope","structural_invalid_primitive")
refuse(sub('"2026-01-02T03:04:05Z"','"2026-01-02T03:04:05+01:00"',o,fixed=TRUE),
 "offset_not_rebased","structural_invalid_primitive")
refuse(sub('"Patient/DEMO-P"','"Organization/DEMO-P"',o,fixed=TRUE),
 "R5_subject_target_not_inferred","only_relative_synthetic_Patient_reference",a=r5,b=r4,from="5.0.0",to="4.0.1")
refuse(sub('"Patient/DEMO-P"','"https://example.invalid/Patient/DEMO-P"',o,fixed=TRUE),
 "external_reference","only_relative_synthetic_Patient_reference")
refuse(sub('"Patient/DEMO-P"','"Patient/DEMO-P/_history/1"',o,fixed=TRUE),
 "versioned_reference","only_relative_synthetic_Patient_reference")
refuse(paste0(base,',"valueAttachment":{"contentType":"text/plain","data":"aGk="}}'),
 "R5_attachment_choice","unreviewed_value_choice",a=r5,b=r4,from="5.0.0",to="4.0.1")
refuse(paste0(base,',"triggeredBy":[{"observation":{"reference":"Observation/DEMO-Q"},"type":"reflex"}]}'),
 "R5_triggeredBy_removed","removed_in_target",a=r5,b=r4,from="5.0.0",to="4.0.1")
refuse(paste0(base,',"unknownField":"x"}'),"unknown_field","unknown_or_unreviewed_field")
refuse(paste0(base,',"meta":{"versionId":"1"}}'),"history_not_rebased","not_in_reviewed_subset")
refuse(paste0(base,',"modifierExtension":[{"url":"https://example.invalid/flag","valueBoolean":true}]}'),
 "modifier_not_silently_dropped","not_in_reviewed_subset")
refuse(paste0(base,',"valueQuantity":{"value":1,"comparator":"<"}}'),
 "quantity_comparator_outside_subset","unreviewed_datatype_member")
refuse(paste0(base,',"valueQuantity":{"value":1,"code":"qa"}}'),
 "quantity_missing_system","quantity_code_requires_system")
refuse(paste0(base,',"valueQuantity":{"value":1e999}}'),"overflow_not_emitted","decimal_lexical_subset")
refuse(paste0(base,',"valueQuantity":{"value":1e-999}}'),"underflow_not_emitted","decimal_lexical_subset")
refuse(paste0(base,',"valueQuantity":{"value":',strrep("1",41),'}}'),
 "precision_bound","decimal_lexical_subset")
refuse(paste0(base,',"valueInteger":1.0}'),"integer_lexical_guard","integer_lexical_subset")
refuse(paste0(base,',"valueInteger":2147483648}'),"integer_range","structural_invalid_primitive")
refuse(paste0(base,',"valueString":"x","valueBoolean":true}'),"choice_conflict","structural_choice_cardinality")
refuse('{"resourceType":"Observation","id":"DEMO-O","status":"final"}',"missing_code","structural_cardinality")
refuse('{"resourceType":"Patient","id":"DEMO-P","id":"DEMO-Q"}',"duplicate_member","invalid_literal_or_duplicate_member")
refuse('{"resourceType":"Patient","id":"DEMO-P","identifier":[{"system":"https://example.invalid/id","value":"a","value":"b"}]}',
 "nested_duplicate","duplicate_member_or_depth_limit")
refuse(c(charToRaw(p),as.raw(0),charToRaw("junk")),"raw_NUL","raw_NUL")
refuse("https://example.invalid/file.json","no_URL_or_file","literal_resource_object_required")
refuse(list(resourceType="Patient",id="DEMO-P"),"no_R_list_precision","literal_UTF8_JSON_required")
checked("strict_default_error_no_output",function(){
 e <- tryCatch(build_semantic_r4_r5(paste0(base,',"unknownField":"x"}'),r4,r5,"4.0.1","5.0.0","labA"),error=identity)
 stopifnot(inherits(e,"fhirbuild_semantic_error"),!e$result$accepted,is.null(e$result$resource_json),any(e$result$loss_ledger$status=="unmapped"))
 report("strict_default_error_no_output","PASS")
})
cat("SEMANTIC_SUMMARY\n");print(table(results))
if(any(results=="FAIL")) stop("Semantic experiment incomplete; consult diagnostic ledger.")
cat("SEMANTIC complete; no clinical validation, no source data reserialization.\n")
