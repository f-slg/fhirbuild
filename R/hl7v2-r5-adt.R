# Separate experimental synthetic A01 source adapter -> exact R5 shape.
# No generic R4-to-R5 conversion or arbitrary HL7 message/clinical claim.
adt_r5_error <- function(code) {
  fail("Synthetic R5 admission preview rejected; no target resources emitted.",
       c("fhirbuild_hl7v2_r5_error","fhirbuild_hl7v2_error"),code=code)
}

adt_r5_model <- function(model,target) {
  if (!identical(target,"5.0.0")) adt_r5_error("unsupported_target")
  if (!inherits(model,"fhirbuild_core_model") ||
      !identical(model$version,"5.0.0") ||
      !is_scalar_text(model$candidate_sha) ||
      !model$candidate_sha %in% core_multirelease_pins ||
      !identical(model$manifest_fingerprint,
        "sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1"))
    adt_r5_error("exact_r5_model_required")
  # Reuse exact provider, identity and manifest gates, not version strings alone.
  build_core_catalog(model)
  el <- build_core_elements(model,"Encounter")$elements
  field <- function(path,min,max,type) {
    i <- which(el$path==path)
    length(i)==1L && identical(as.integer(el$min[[i]]),min) &&
      identical(as.character(el$max[[i]]),max) &&
      identical(as.character(el$type_codes[[i]]),type)
  }
  if (!field("Encounter.class",0L,"*","CodeableConcept") ||
      !field("Encounter.status",1L,"1","code") ||
      !field("Encounter.subject",0L,"1","Reference"))
    adt_r5_error("r5_model_contract_mismatch")
  invisible(TRUE)
}

#' Preview one synthetic HL7 v2.5.1 A01 inpatient admission as R5.
build_hl7v2_r5_adt <- function(message, model, runner, runner_sha256,
                              target="5.0.0") {
  adt_r5_model(model,target)
  if (missing(runner_sha256) || !is_scalar_text(runner_sha256) ||
      nchar(runner_sha256,type="bytes")!=64L ||
      !grepl("^[0-9a-f]{64}$",runner_sha256))
    adt_r5_error("runner_pin_required")
  if (!requireNamespace("digest",quietly=TRUE)) adt_r5_error("optional_dependency_unavailable")
  bytes <- .adt_batch_bytes(message)
  hash <- function(x) digest::digest(x,algo="sha256",serialize=FALSE)
  # Reuse negotiated parser and R-side source/graph/hash verification from the
  # existing R4 synthetic adapter. This is an intermediate, not R5 wire.
  r4 <- build_hl7v2(bytes,runner,runner_sha256=runner_sha256)
  if (!identical(r4$input_sha256,hash(bytes)) ||
      !identical(r4$runner_sha256,runner_sha256)) adt_r5_error("source_identity_mismatch")
  p <- r4$bundle$entry[[1L]]$resource
  e <- r4$bundle$entry[[2L]]$resource
  # Explicit A01/I synthetic negotiation only. In particular do not carry
  # forward the separate R4 A04/planned synthetic convention as clinical fact.
  if (!identical(e$status,"in-progress") ||
      !identical(e$class,list(system="http://terminology.hl7.org/CodeSystem/v3-ActCode",code="IMP")))
    adt_r5_error("unsupported_r5_admission_event")
  # The only target-specific transformation: R5 Encounter.class is a
  # repeating CodeableConcept, not the single R4 Coding.
  e$class <- list(list(coding=list(e$class)))
  target_resources <- list(Patient=p,Encounter=e)
  inspected <- lapply(target_resources,function(x)
    build_release_inspect(model,x,preview=TRUE,datatypes=TRUE))
  if (!all(vapply(seq_along(inspected),function(i){
    z<-inspected[[i]]
    identical(z$version,target) &&
      identical(z$model_manifest,model$manifest_fingerprint) &&
      identical(z$status,"supported_subset") &&
      isTRUE(z$structural_checks_complete) && identical(z$resource,target_resources[[i]])
  },logical(1)))) adt_r5_error("r5_structural_subset_rejected")
  keys <- c(paste0("Patient/",p$id),paste0("Encounter/",e$id))
  # Explicit closed two-resource target graph, not a general R5 graph resolver.
  if (!hl7v2_id(p$id)||!hl7v2_id(e$id)||!identical(p$resourceType,"Patient")||
      !identical(e$resourceType,"Encounter")||anyDuplicated(keys)||
      !identical(e$subject,list(reference=keys[[1L]])))
    adt_r5_error("r5_target_graph_mismatch")
  urls <- paste0("https://example.invalid/fhir/",keys)
  if (!identical(vapply(r4$bundle$entry,function(x)x$fullUrl,character(1)),urls))
    adt_r5_error("r5_target_graph_mismatch")
  bundle <- list(resourceType="Bundle",type="collection",
    entry=list(list(fullUrl=urls[[1L]],resource=p),list(fullUrl=urls[[2L]],resource=e)))
  wire <- as.character(jsonlite::toJSON(bundle,auto_unbox=TRUE,null="null",digits=NA))
  if (nchar(wire,type="bytes")>4194304L || !identical(hl7v2_json(wire),bundle))
    adt_r5_error("r5_wire_mismatch")
  ledger <- data.frame(source=c("PID","MSH-9/PV1-2","PV1-2","PV1-19/PID-3",
                                "MSH/EVN/PID/PV1 transport metadata"),
    target=c("Patient subset","Encounter.status","Encounter.class[0].coding[0]",
             "Encounter.identifier / subject.reference","not emitted"),
    status=c("preserved","explicit_synthetic_policy","explicit_shape_transform",
             "preserved_closed_identity","not_mapped"),
    stringsAsFactors=FALSE)
  list(target=target,mapping="synthetic-adt-a01-r5-v1",source_version="2.5.1",
       source_bytes=bytes,input_sha256=hash(bytes),runner_sha256=runner_sha256,
       intermediate_r4_sha256=hash(charToRaw(r4$json)),target_bundle_sha256=hash(charToRaw(wire)),
       model_manifest=model$manifest_fingerprint,provider_candidate_sha=model$candidate_sha,
       bundle_json=wire,bundle=bundle,ledger=ledger,
       transport_metadata_not_mapped=unlist(r4$transportMetadataNotMapped,use.names=FALSE),
       structural_evidence=lapply(inspected,function(z)
         z[c("version","model_manifest","definition_fingerprint","datatype_fingerprints",
             "status","diagnostics","conformance")]),
       graph_status="explicit_two_resource_local_reference_checked",
       official_validator="not_run",clinical_validation=FALSE,remote_writes=FALSE,
       scope="synthetic A01 inpatient admission only; R5 base structural subset and local graph; not full v2 or FHIR conformance")
}
