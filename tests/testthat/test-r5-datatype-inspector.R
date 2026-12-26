r5_datatype_model <- function() {
  skip_if_not_installed("fhircore")
  directory <- Sys.getenv("FHIRBUILD_R5_INSPECTION_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!nzchar(directory) || !nzchar(pin), "exact local R5 model required")
  build_core_model(directory, "5.0.0", pin, max_cached = 8L)
}

test_that("explicit datatype mode checks nested known shapes through shared exact R5 core", {
  model <- r5_datatype_model()
  patient <- list(resourceType="Patient", id="DEMO-p", active=TRUE,
    identifier=list(list(system="urn:demo:synthetic", value="DEMO-token")),
    name=list(list(family="Synthetic", given=list("Demo"),
                   period=list(start="2000-01-01"))),
    address=list(list(line=list("Synthetic street"), city="Demo", country="EC")),
    photo=list(list(contentType="image/png", title="Synthetic metadata only")))
  out <- build_r5_inspect(model,patient,preview=TRUE,datatypes=TRUE)
  expect_identical(out$status,"supported_subset")
  expect_identical(out$resource,patient)
  expect_setequal(names(out$datatype_fingerprints),
                  c("Identifier","HumanName","Period","Address","Attachment"))
  for (dt in names(out$datatype_fingerprints)) {
    exact <- fhircore::core_model_datatype_elements(model$handle,dt)
    expect_identical(out$datatype_fingerprints[[dt]],exact$fingerprint)
  }
  expect_null(build_r5_inspect(model,patient,datatypes=TRUE)$resource)
  expect_identical(build_r5_inspect(model,patient,preview=TRUE)$status,"unsupported")
  obs <- list(resourceType="Observation",id="DEMO-obs",status="final",
    code=list(coding=list(list(system="urn:demo:codes",code="demo")),text="Synthetic"),
    subject=list(reference="Patient/DEMO-p",type="Patient"),
    effectivePeriod=list(start="2000-01-01T00:00:00Z",end="2000-01-02T00:00:00Z"),
    valueQuantity=list(unit="mg",system="http://unitsofmeasure.org",code="mg"))
  out <- build_r5_inspect(model,obs,preview=TRUE,datatypes=TRUE)
  expect_identical(out$status,"supported_subset")
  expect_identical(out$resource,obs)
  expect_setequal(names(out$datatype_fingerprints),
                  c("Coding","CodeableConcept","Reference","Period","Quantity"))
  expect_true("FHIRPath_invariants_not_evaluated" %in% out$conformance)
  expect_true("references_not_resolved" %in% out$conformance)
  expect_true("wire_precision_not_evaluated" %in% out$conformance)
})

test_that("datatype mode remains fail-closed for unsupported payloads and malformed nested fields", {
  model <- r5_datatype_model()
  p <- list(resourceType="Patient",id="DEMO-p")
  o <- list(resourceType="Observation",id="DEMO-o",status="final",code=list(text="synthetic"))
  neg <- list(
    list(x=c(p,list(name=list(list(family="Synthetic",given="Demo")))), code="nonempty_plain_array_required"),
    list(x=c(p,list(name=list(list(family="Synthetic",unknownPrivate="never echo")))), code="unknown_element"),
    list(x=c(p,list(name=list(list(family="Synthetic",period=list(start="2001-02-29"))))), code="primitive_subset_mismatch"),
    list(x=c(p,list(identifier=list(list(system="urn:demo",value="demo",extension=list(list(url="urn:demo")))))), code="extensions_contained_or_rules_not_evaluated"),
    list(x=c(p,list(photo=list(list(title="synthetic",data="REVNTw==")))), code="attachment_payload_not_evaluated"),
    list(x=c(p,list(photo=list(list(title="synthetic",url="https://example.invalid/a")))), code="attachment_payload_not_evaluated"),
    list(x=c(o,list(valueQuantity=list(value=1.25,unit="mg"))), code="quantity_precision_not_evaluated"),
    list(x=c(o,list(subject=list(reference="https://example.invalid/Patient/DEMO-p"))), code="reference_form_not_supported"),
    list(x=c(o,list(subject=list(reference="Binary/DEMO-b"))), code="reference_target_mismatch"),
    list(x=c(o,list(subject=list(reference="Patient/DEMO-p",type="Group"))), code="reference_type_mismatch"),
    list(x=c(o,list(subject=list(identifier=list(system="urn:demo",value="demo")))), code="reference_form_not_supported"),
    list(x=c(o,list(subject=list(reference="Patient/DEMO-p/_history/1"))), code="reference_form_not_supported"),
    list(x=c(o,list(subject=list(reference="#contained"))), code="reference_form_not_supported"),
    list(x=c(o,list(subject=list(reference="Patient/DEMO-p",identifier=list(value="demo")))), code="reference_identifier_not_evaluated"),
    list(x=c(p,list(name=list(list(family="Synthetic","_family"=list())))), code="extensions_contained_or_rules_not_evaluated"),
    list(x=c(o,list(valueQuantity=list(unit="mg"),valueString="synthetic")), code="multiple_choice_alternatives"),
    list(x=c(p,list(photo=replicate(101L,list(title="synthetic"),simplify=FALSE))), code="nonempty_plain_array_required")
  )
  for (n in neg) {
    actual <- build_r5_inspect(model,n$x,preview=TRUE,datatypes=TRUE)
    expect_identical(actual$diagnostics$code,n$code)
    expect_false(actual$structural_checks_complete)
    expect_null(actual$resource)
    expect_false(grepl("unknownPrivate|never echo",actual$diagnostics$path))
  }
  # Shared total text bound is cumulative across nested datatype fields.
  oversized <- c(p,list(name=replicate(20L,list(family=paste(rep("a",65536L),collapse="")),simplify=FALSE)))
  bounded <- build_r5_inspect(model,oversized,preview=TRUE,datatypes=TRUE)
  expect_identical(bounded$diagnostics$code,"text_budget")
  expect_null(bounded$resource)
  expect_error(build_r5_inspect(model,p,datatypes=NA),class="fhirbuild_model_error")
})

r5_generate_complex_probe <- function(type, elements, resource_types) {
  values <- list(id="DEMO-value",string="synthetic",code="demo",markdown="synthetic",
    boolean=TRUE,uri="urn:demo:synthetic",url="https://example.invalid/demo",
    canonical="https://example.invalid/demo",integer=1L,positiveInt=1L,unsignedInt=1L,
    date="2000-01-01",dateTime="2000-01-01T00:00:00Z",instant="2000-01-01T00:00:00Z",
    time="00:00:00",base64Binary="REVNTw==",oid="urn:oid:1.2.3",
    uuid="urn:uuid:00000000-0000-4000-8000-000000000000")
  complex_values <- list(
    Identifier=list(system="urn:demo:synthetic",value="DEMO-token"),
    HumanName=list(family="Synthetic",given=list("Demo")),
    Coding=list(system="urn:demo:codes",code="demo"),
    CodeableConcept=list(coding=list(list(system="urn:demo:codes",code="demo"))),
    Period=list(start="2000-01-01"),
    Address=list(city="Demo"),
    Quantity=list(unit="mg",system="http://unitsofmeasure.org",code="mg"),
    Attachment=list(contentType="text/plain",title="Synthetic metadata only")
  )
  choose <- function(d,j,path,depth) {
    ts <- fhirbuild:::model_types(list(type=d$type_details[[j]]))
    prefer <- ts[ts %in% c(names(values),"BackboneElement")]
    if (!length(prefer)) prefer <- ts[ts %in% c(names(complex_values),"Reference")]
    ty <- if (length(prefer)) prefer[[1L]] else if (length(ts)) ts[[1L]] else NA_character_
    key <- substring(d$path[[j]],nchar(path)+2L)
    if (d$choice[[j]] && !is.na(ty))
      key <- paste0(sub("\\[x\\]$","",key),fhirbuild:::model_choice_name(ty))
    v <- if (!is.na(ty) && ty %in% names(values)) values[[ty]] else
      if (identical(ty,"BackboneElement") && depth<8L)
        make_obj(d$path[[j]],depth+1L) else if (!is.na(ty) && ty %in% names(complex_values))
        complex_values[[ty]] else if (identical(ty,"Reference")) {
          targets <- d$target_profiles[[j]][[match(ty,ts)]]
          base <- "http://hl7.org/fhir/StructureDefinition/"
          wanted <- substring(targets,nchar(base)+1L)
          type_choice <- intersect(wanted,resource_types)
          target <- if (length(type_choice)) type_choice[[1L]] else "Patient"
          list(reference=paste0(target,"/DEMO-ref"))
        } else list(SyntheticPlaceholder=TRUE)
    if (d$max[[j]]!="1") v <- replicate(max(1L,min(d$min[[j]],100L)),v,simplify=FALSE)
    setNames(list(v),key)
  }
  make_obj <- function(path,depth) {
    prefix <- paste0(path,".")
    d <- elements[startsWith(elements$path,prefix) &
      !grepl(".",substring(elements$path,nchar(prefix)+1L),fixed=TRUE),,drop=FALSE]
    keys <- substring(d$path,nchar(prefix)+1L)
    out <- if (depth==0L) list(resourceType=type,id="DEMO-generated") else list(id="DEMO-backbone")
    needed <- which(d$min>0L & keys!="id")
    # Add at least one known non-id primitive if there are no mandatory fields.
    # This probes actual metadata, not an ID-only pseudo-valid resource.
    if (!length(needed) && depth==0L) {
      for (j in which(d$max!="0" & !d$choice & !keys %in%
                     c("id","implicitRules","extension","modifierExtension","contained"))) {
        ts <- fhirbuild:::model_types(list(type=d$type_details[[j]]))
        if (length(ts)==1L && ts %in% names(values)) { needed <- j; break }
      }
    }
    for (j in needed) out <- c(out,choose(d,j,path,depth))
    out
  }
  make_obj(type,0L)
}

test_that("all R5 generated probes revisit exact required fields with safe complex datatype fixtures", {
  model <- r5_datatype_model()
  resource_types <- sort(build_core_catalog(model)$resource_type[!build_core_catalog(model)$abstract])
  baseline <- read.csv("fixtures/r5-inspector-baseline.csv",stringsAsFactors=FALSE)
  expect_identical(sort(baseline$type),resource_types)
  report <- vector("list",length(resource_types))
  for (i in seq_along(resource_types)) {
    ty <- resource_types[[i]]
    schema <- build_core_elements(model,ty)
    fixture <- r5_generate_complex_probe(ty,schema$elements,resource_types)
    reviewed <- build_r5_inspect(model,fixture,preview=TRUE,datatypes=TRUE)
    expect_true(reviewed$status %in% c("supported_subset","unsupported","rejected"),info=ty)
    if (reviewed$status=="supported_subset") {
      expect_identical(reviewed$resource,fixture,info=ty)
      for (dt in names(reviewed$datatype_fingerprints)) {
        locked <- fhircore::core_model_datatype_elements(model$handle,dt)
        expect_identical(reviewed$datatype_fingerprints[[dt]],locked$fingerprint)
      }
    } else expect_null(reviewed$resource)
    before <- baseline[baseline$type==ty,]
    # Preserve original generated-probe support; do not regress by broadening
    # the default inspector. The original baseline test suite is rerun in CI.
    if (identical(before$generated_probe,"supported_subset"))
      expect_identical(reviewed$status,"supported_subset",info=ty)
    bad <- build_r5_inspect(model,c(fixture,list(NotARealElement=TRUE)),preview=TRUE,datatypes=TRUE)
    expect_null(bad$resource)
    report[[i]] <- data.frame(type=ty,baseline=before$generated_probe,
      generated_complex_probe=reviewed$status,code=reviewed$diagnostics$code,
      checked_datatypes=paste(sort(names(reviewed$datatype_fingerprints)),collapse=";"),
      stringsAsFactors=FALSE)
  }
  table <- do.call(rbind,report)
  cat("\nR5 complex-mode generated required structure probes, not conformance:\n")
  write.table(table,file="",sep=",",row.names=FALSE,quote=TRUE)
  print(base::table(table$baseline, table$generated_complex_probe))
  expect_equal(nrow(table),158L)
  delta <- sum(table$baseline=="unsupported" & table$generated_complex_probe=="supported_subset")
  cat("Newly supported generated structural subsets:",delta,"\n")
  expect_gt(delta,0L)
})
