modern_model_for_test <- function() {
  skip_if_not_installed("fhircore")
  directory <- Sys.getenv("FHIRBUILD_MODERN_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  version <- Sys.getenv("FHIRBUILD_MODERN_VERSION")
  skip_if(!nzchar(directory) || !nzchar(pin) || !nzchar(version),
          "exact local modern model required")
  build_core_model(directory,version,pin,max_cached=8L)
}

test_that("release-specific simple and nested fixtures use the exact modern snapshot", {
  model <- modern_model_for_test()
  v <- model$version
  family <- if (v=="1.0.2") list("Synthetic") else "Synthetic"
  p <- list(resourceType="Patient",id="DEMO-p",active=TRUE,gender="unknown",
    birthDate="2000-02-29",name=list(list(family=family,given=list("Demo"))),
    identifier=list(list(system="urn:demo:synthetic",value="DEMO-token")))
  preview <- build_release_inspect(model,p,datatypes=TRUE,preview=TRUE)
  expect_identical(preview$status,"supported_subset",info=v)
  expect_identical(preview$resource,p)
  expect_identical(preview$version,v)
  expect_identical(preview$release_stability,
    if (v=="6.0.0-snapshot1") "experimental_exact_snapshot" else "exact_published_edition")
  expect_true("FHIRPath_invariants_not_evaluated" %in% preview$conformance)
  wrong <- p
  wrong$name[[1L]]$family <- if (v=="1.0.2") "Synthetic" else list("Synthetic")
  invalid <- build_release_inspect(model,wrong,datatypes=TRUE,preview=TRUE)
  expect_identical(invalid$status,"rejected")
  expect_null(invalid$resource)
  obs <- list(resourceType="Observation",id="DEMO-obs",status="final",
    code=list(text="Synthetic"),subject=list(reference="Patient/DEMO-p"),
    valueString="synthetic")
  out <- build_release_inspect(model,obs,datatypes=TRUE,preview=TRUE)
  expect_identical(out$status,"supported_subset",info=v)
  expect_identical(out$resource,obs)
  expect_true("references_not_resolved" %in% out$conformance)
  expect_true("Reference" %in% names(out$datatype_fingerprints))
  bad <- obs; bad$subject$reference <- "Binary/DEMO-b"
  rejected <- build_release_inspect(model,bad,datatypes=TRUE,preview=TRUE)
  expect_false(rejected$structural_checks_complete)
  expect_null(rejected$resource)
  abs <- obs; abs$subject$reference <- "https://example.invalid/Patient/DEMO-p"
  unsupported <- build_release_inspect(model,abs,datatypes=TRUE,preview=TRUE)
  expect_identical(unsupported$status,"unsupported")
  expect_null(unsupported$resource)
  wrong <- model; wrong$version <- "0.0.82"
  expect_error(build_release_inspect(wrong,p),class="fhirbuild_model_error")
  wrong <- model; wrong$candidate_sha <- "2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653"
  expect_error(build_release_inspect(wrong,p),class="fhirbuild_model_error")
  wrong <- p; wrong$extension <- list(list(url="urn:demo"))
  expect_null(build_release_inspect(model,wrong,datatypes=TRUE,preview=TRUE)$resource)
  expect_null(build_release_inspect(model,p,datatypes=TRUE)$resource)
})


modern_generate <- function(type, elements, resource_types, datatype_types, version) {
  values <- list(id="DEMO-value",string="synthetic",code="demo",markdown="synthetic",
    boolean=TRUE,uri="urn:demo:synthetic",url="https://example.invalid/demo",
    canonical="https://example.invalid/demo",integer=1L,positiveInt=1L,unsignedInt=1L,
    date="2000-01-01",dateTime="2000-01-01T00:00:00Z",instant="2000-01-01T00:00:00Z",
    time="00:00:00",base64Binary="REVNTw==",oid="urn:oid:1.2.3",
    uuid="urn:uuid:00000000-0000-4000-8000-000000000000")
  complex_values <- list(
    Identifier=list(system="urn:demo:synthetic",value="DEMO-token"),
    HumanName=list(family=if (version=="1.0.2") list("Synthetic") else "Synthetic",given=list("Demo")),
    Coding=list(system="urn:demo:codes",code="demo"),
    CodeableConcept=list(coding=list(list(system="urn:demo:codes",code="demo"))),
    Period=list(start="2000-01-01"),
    Address=list(city="Demo"),
    Quantity=list(unit="mg",system="http://unitsofmeasure.org",code="mg"),
    Attachment=list(contentType="text/plain",title="Synthetic metadata only")
  )
  if (version %in% c("4.3.0","5.0.0","6.0.0-snapshot1"))
    complex_values$CodeableReference <- list(concept=list(text="Synthetic"))
  if (version!="1.0.2")
    complex_values$TriggerDefinition <- setNames(list("named-event","DEMO-trigger"),
      c("type",if (version=="3.0.2") "eventName" else "name"))
  if (version %in% c("4.0.1","4.3.0","5.0.0","6.0.0-snapshot1"))
    complex_values$Money <- list(value=1L,currency="USD")
  if(version %in% c("1.0.2","3.0.2"))
    complex_values$ElementDefinition <- list(path="DemoRecord.syntheticField")
  complex_values <- complex_values[names(complex_values) %in% datatype_types]
  type_codes <- function(row) vapply(row,function(t)
    tryCatch(fhirbuild:::model_types(list(type=list(t)))[[1L]],
             fhirbuild_model_error=function(e) NA_character_),character(1))
  choose <- function(d,j,path,depth) {
    ts <- type_codes(d$type_details[[j]])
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
          idx <- which(ts=="Reference")
          targets <- if (version=="1.0.2")
            unlist(d$type_profiles[[j]][idx],use.names=FALSE) else
            unlist(d$target_profiles[[j]][idx],use.names=FALSE)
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
        ts <- type_codes(d$type_details[[j]])
        if (length(ts)==1L && !is.na(ts) && ts %in% names(values)) { needed <- j; break }
      }
    }
    for (j in needed) out <- c(out,choose(d,j,path,depth))
    out
  }
  out <- make_obj(type,0L)
  # Two exact historical release-specific, more informative fixtures; never
  # reinterpret modern Money layout or assert that distinct identities merge.
  if (version=="1.0.2" && type=="PaymentReconciliation")
    out$total <- list(value=1L,system="urn:iso:std:iso:4217",code="USD")
  if (version=="3.0.2" && type=="Linkage")
    out$item <- list(list(type="source",resource=list(reference="Patient/DEMO-one")),
                     list(type="alternate",resource=list(reference="Patient/DEMO-two")))
  out
}



test_that("all exact resource names receive systematic bounded release-specific probes", {
  model <- modern_model_for_test()
  v <- model$version
  expected <- c("1.0.2"=94L,"3.0.2"=117L,"4.0.1"=146L,"4.3.0"=141L,
    "5.0.0"=158L,"6.0.0-snapshot1"=120L)
  catalog <- build_core_catalog(model)
  types <- sort(catalog$resource_type[!catalog$abstract])
  expect_length(types,expected[[v]])
  dc <- fhircore::core_model_datatypes(model$handle)
  expect_identical(length(unique(dc$datatype)),nrow(dc))
  datatype_types <- dc$datatype[!dc$abstract & dc$kind=="complex-type"]
  rows <- vector("list",length(types))
  for (i in seq_along(types)) {
    ty <- types[[i]]
    metadata <- build_core_elements(model,ty)
    prefix <- paste0(ty,".")
    d <- metadata$elements[startsWith(metadata$elements$path,prefix) &
      !grepl(".",substring(metadata$elements$path,nchar(prefix)+1L),fixed=TRUE),,drop=FALSE]
    nreq <- sum(d$min>0L & d$path!=paste0(ty,".id"))
    minimal <- build_release_inspect(model,list(resourceType=ty,id="DEMO-min"),preview=TRUE)
    if (minimal$status=="supported_subset") {
      expect_equal(nreq,0L,info=ty)
      expect_identical(minimal$resource,list(resourceType=ty,id="DEMO-min"))
    } else expect_null(minimal$resource)
    # Put unknown element first in otherwise synthetic root; no partial output.
    unknown <- build_release_inspect(model,list(resourceType=ty,NotARealElement=TRUE,
                      id="DEMO-unknown"),preview=TRUE)
    expect_false(unknown$structural_checks_complete,info=ty)
    expect_null(unknown$resource)
    probe <- modern_generate(ty,metadata$elements,types,datatype_types,v)
    got <- build_release_inspect(model,probe,preview=TRUE,datatypes=TRUE,
      advanced=TRUE,integer_decimal=TRUE)
    expect_true(got$status %in% c("supported_subset","unsupported","rejected"),info=ty)
    if (got$status=="supported_subset") {
      expect_identical(got$resource,probe,info=ty)
      expect_identical(got$definition_fingerprint,metadata$fingerprint)
      for (dt in names(got$datatype_fingerprints)) {
        exact <- fhircore::core_model_datatype_elements(model$handle,dt)
        expect_identical(got$datatype_fingerprints[[dt]],exact$fingerprint)
      }
    } else expect_null(got$resource)
    rows[[i]] <- data.frame(version=v,type=ty,required_root=nreq,
      id_probe=minimal$status,unknown_probe=unknown$status,generated_fields=length(probe)-1L,
      generated_status=got$status,path=got$diagnostics$path,code=got$diagnostics$code,
      datatype=got$diagnostics$datatype,
      checked_datatypes=paste(sort(names(got$datatype_fingerprints)),collapse=";"),
      stringsAsFactors=FALSE)
  }
  report <- do.call(rbind,rows)
  cat("\nEXACT MODERN GENERATED STRUCTURAL PROBES (not conformance):\n")
  write.table(report,file="",sep=",",row.names=FALSE,quote=TRUE,na="")
  cat("Modern release",v,"distinct concrete types inspected",nrow(report),"\n")
  print(base::table(report$generated_status))
  print(base::table(report$unknown_probe))
  print(base::table(report$id_probe))
  expect_equal(nrow(report),expected[[v]])
  expect_equal(sum(report$generated_status=="supported_subset"),expected[[v]])
  expect_true(all(report$unknown_probe=="rejected"))
})

test_that("historical DataElement only previews a path-only real ElementDefinition", {
  model <- modern_model_for_test()
  v <- model$version
  skip_if(!v %in% c("1.0.2","3.0.2"),"legacy editions only")
  catalog <- build_core_catalog(model)
  dc <- fhircore::core_model_datatypes(model$handle)
  probe <- modern_generate("DataElement",build_core_elements(model,"DataElement")$elements,
    catalog$resource_type[!catalog$abstract],dc$datatype[!dc$abstract&dc$kind=="complex-type"],v)
  run <- function(x,advanced=TRUE) build_release_inspect(model,x,preview=TRUE,datatypes=TRUE,
    advanced=advanced,integer_decimal=advanced)
  ok <- run(probe)
  expect_identical(ok$status,"supported_subset")
  expect_identical(ok$resource,probe)
  expected <- if(v=="1.0.2")
    "sha256:61640b58d862419461956d1e9e9653a69548d5029e8f30a4b59c199829b20a7f" else
    "sha256:2c800fc363faceee28c9b4592d81b3ea6d9fe805480306e0a897d78c62367038"
  expect_identical(ok$datatype_fingerprints[["ElementDefinition"]],expected)
  expect_null(run(probe,FALSE)$resource)
  bad <- probe; bad$element[[1]] <- list(id="DEMO-no-path")
  expect_null(run(bad)$resource)
  bad <- probe; bad$element[[1]]$path <- "not a path"
  expect_null(run(bad)$resource)
  bad <- probe; bad$element[[1]]$min <- 1L
  expect_null(run(bad)$resource)
  bad <- probe; bad$element[[1]]$path <- 12L
  expect_null(run(bad)$resource)
  expect_true("profiles_not_evaluated" %in% ok$conformance)
})

test_that("DSTU2 PaymentReconciliation total uses exact constrained Quantity profile", {
  model <- modern_model_for_test()
  skip_if(model$version!="1.0.2","DSTU2 only")
  catalog <- build_core_catalog(model)
  dc <- fhircore::core_model_datatypes(model$handle)
  probe <- modern_generate("PaymentReconciliation",build_core_elements(model,"PaymentReconciliation")$elements,
    catalog$resource_type[!catalog$abstract],dc$datatype[!dc$abstract&dc$kind=="complex-type"],model$version)
  run <- function(x,integer=TRUE) build_release_inspect(model,x,preview=TRUE,datatypes=TRUE,
    advanced=TRUE,integer_decimal=integer)
  ok <- run(probe)
  expect_identical(ok$status,"supported_subset")
  expect_identical(ok$resource,probe)
  expect_identical(ok$historical_profile_fingerprints[["DSTU2-Money"]],
                  "sha256:a779716fd02cf4a1e1ccabcac4b97eeebebafd3dc7d6ed40c72d712baa86e40c")
  expect_true("Quantity" %in% names(ok$datatype_fingerprints))
  expect_null(run(probe,FALSE)$resource)
  for (total in list(list(value=1L,system="http://unitsofmeasure.org",code="mg"),
                    list(value=1L,code="USD"),
                    list(value=1L,system="urn:iso:std:iso:4217"),
                    list(value=1.0,system="urn:iso:std:iso:4217",code="USD"),
                    list(value=-1L,system="urn:iso:std:iso:4217",code="USD"),
                    list(value=1L,system="urn:iso:std:iso:4217",code="XXX"))) {
    bad <- probe; bad$total <- total
    expect_null(run(bad)$resource)
  }
  expect_true("wire_precision_not_evaluated" %in% ok$conformance)
})

test_that("STU3 Linkage unqualified exact field permits concrete distinct synthetic references only", {
  model <- modern_model_for_test()
  skip_if(model$version!="3.0.2","STU3 only")
  probe <- list(resourceType="Linkage",id="DEMO-links",item=list(
    list(type="source",resource=list(reference="Patient/DEMO-one")),
    list(type="alternate",resource=list(reference="Patient/DEMO-two"))))
  run <- function(x) build_release_inspect(model,x,preview=TRUE,datatypes=TRUE,advanced=TRUE)
  ok <- run(probe)
  expect_identical(ok$status,"supported_subset")
  expect_identical(ok$resource,probe)
  expect_true("references_not_resolved" %in% ok$conformance)
  bad <- probe; bad$item <- bad$item[1L]; expect_null(run(bad)$resource)
  bad <- probe; bad$item[[2]]$type <- "demo"; expect_null(run(bad)$resource)
  bad <- probe; bad$item[[2]]$resource$reference <- "Patient/DEMO-one"
  expect_null(run(bad)$resource)
  bad <- probe; bad$item[[2]]$resource$reference <- "Unknown/DEMO-two"
  expect_null(run(bad)$resource)
  bad <- probe; bad$item[[2]]$resource$reference <- "Resource/DEMO-two"
  expect_null(run(bad)$resource)
  bad <- probe; bad$item[[2]]$resource$reference <- "https://example.invalid/Patient/DEMO-two"
  expect_null(run(bad)$resource)
})
