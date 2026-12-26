r5_model_for_tests <- function() {
  skip_if_not_installed("fhircore")
  directory <- Sys.getenv("FHIRBUILD_R5_INSPECTION_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!nzchar(directory) || !nzchar(pin), "exact local R5 model required")
  build_core_model(directory, "5.0.0", pin, max_cached = 2L)
}

test_that("known R5 complete structural-subset fixtures are opt-in only", {
  model <- r5_model_for_tests()
  fixtures <- list(
    list(resourceType="Patient", id="DEMO-p", active=TRUE, gender="unknown", birthDate="2000-02-29"),
    list(resourceType="Binary", id="DEMO-b", contentType="text/plain", data="REVNTw=="),
    list(resourceType="Bundle", id="DEMO-bundle", type="collection"),
    list(resourceType="Parameters", id="DEMO-params",
         parameter=list(list(name="demo", valueString="synthetic"))),
    list(resourceType="OperationOutcome", id="DEMO-outcome",
         issue=list(list(severity="information", code="informational", diagnostics="synthetic")))
  )
  for (fixture in fixtures) {
    probe <- build_r5_inspect(model, fixture)
    expect_identical(probe$status, "supported_subset", info=fixture$resourceType)
    expect_true(probe$structural_checks_complete)
    expect_null(probe$resource)
    expect_true("FHIRPath_invariants_not_evaluated" %in% probe$conformance)
    preview <- build_r5_inspect(model, fixture, preview=TRUE)
    expect_identical(preview$resource, fixture)
    expect_identical(preview$resource_type, fixture$resourceType)
    expect_match(preview$definition_fingerprint, "^sha256:[a-f0-9]{64}$")
  }
})

test_that("strict unsupported and malformed inputs never emit partial preview", {
  model <- r5_model_for_tests()
  p <- list(resourceType="Patient", id="DEMO-p", active=TRUE)
  negatives <- list(
    list(x=list(resourceType="patient", id="DEMO-p"), code="unknown_or_abstract_resource_type"),
    list(x=list(resourceType="Resource", id="DEMO-p"), code="unknown_or_abstract_resource_type"),
    list(x=list(resourceType="Patient", id="not-synthetic"), code="synthetic_id_required"),
    list(x=c(p, list(otherPrivateField="not shown")), code="unknown_element"),
    list(x=c(p, list(active=FALSE)), code="plain_resource_object_required"),
    list(x=list(resourceType="Binary", id="DEMO-b"), code="minimum_cardinality"),
    list(x=list(resourceType="OperationOutcome", id="DEMO-o",
                issue=list(list(severity="information"))), code="minimum_cardinality"),
    list(x=list(resourceType="Patient", id="DEMO-p", birthDate="2001-02-29"), code="primitive_subset_mismatch"),
    list(x=list(resourceType="Patient", id="DEMO-p", active=structure(TRUE,class="hidden")), code="primitive_subset_mismatch"),
    list(x=list(resourceType="Binary", id="DEMO-b", contentType="text/plain",
                data="%%%"), code="primitive_subset_mismatch"),
    list(x=c(p,list(name=list(list(family="synthetic")))), code="complex_or_precision_sensitive_datatype"),
    list(x=c(p,list("_active"=list())), code="extensions_contained_or_rules_not_evaluated"),
    list(x=c(p,list(extension=list(list(url="urn:demo")))), code="extensions_contained_or_rules_not_evaluated"),
    list(x=list(resourceType="Parameters",id="DEMO-p",parameter=list(list(name="x",
                valueString="x",valueBoolean=TRUE))), code="multiple_choice_alternatives"),
    list(x=list(resourceType="Parameters",id="DEMO-p",parameter=list(list(name="x",
                valueString="x", part=list(list(name="y"))))), code="unresolved_type_or_content_reference"),
    list(x=list(resourceType="Parameters",id="DEMO-p",parameter=list(name="x",
                valueString="x")), code="nonempty_plain_array_required"),
    list(x=list(resourceType="Parameters",id="DEMO-p",parameter=list(list(name="x",
                valueDecimal=0.01))), code="complex_or_precision_sensitive_datatype")
  )
  for (negative in negatives) {
    out <- build_r5_inspect(model, negative$x, preview=TRUE)
    expect_false(out$structural_checks_complete, info=negative$code)
    expect_null(out$resource, info=negative$code)
    expect_identical(out$diagnostics$code, negative$code)
  }
  expect_false(grepl("otherPrivateField", build_r5_inspect(model, negatives[[4]]$x)$diagnostics$path))
  expect_null(build_r5_inspect(model, "https://example.invalid/fhir.json",preview=TRUE)$resource)
  expect_error(build_r5_inspect(model,p,preview=NA),class="fhirbuild_model_error")
  changed <- model; changed$version <- "4.0.1"
  expect_error(build_r5_inspect(changed,p),class="fhirbuild_model_error")
  changed <- model; changed$manifest_fingerprint <- "fake"
  expect_error(build_r5_inspect(changed,p),class="fhirbuild_model_error")
})

# Deliberately synthetic structural probes, not clinically valid examples.
r5_generate_required_probe <- function(type, elements) {
  values <- list(id="DEMO-value",string="synthetic",code="demo",markdown="synthetic",
    boolean=TRUE,uri="urn:demo:synthetic",url="https://example.invalid/demo",
    canonical="https://example.invalid/demo",integer=1L,positiveInt=1L,unsignedInt=1L,
    date="2000-01-01",dateTime="2000-01-01T00:00:00Z",instant="2000-01-01T00:00:00Z",
    time="00:00:00",base64Binary="REVNTw==",oid="urn:oid:1.2.3",
    uuid="urn:uuid:00000000-0000-4000-8000-000000000000")
  choose <- function(d,j,path,depth) {
    ts <- fhirbuild:::model_types(list(type=d$type_details[[j]]))
    prefer <- ts[ts %in% c(names(values),"BackboneElement")]
    ty <- if (length(prefer)) prefer[[1L]] else if (length(ts)) ts[[1L]] else NA_character_
    key <- substring(d$path[[j]],nchar(path)+2L)
    if (d$choice[[j]] && !is.na(ty))
      key <- paste0(sub("\\[x\\]$","",key),fhirbuild:::model_choice_name(ty))
    v <- if (!is.na(ty) && ty %in% names(values)) values[[ty]] else
      if (identical(ty,"BackboneElement") && depth<8L)
        make_obj(d$path[[j]],depth+1L) else list(SyntheticPlaceholder=TRUE)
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

test_that("all 158 R5 types are inspected, missing required fields reject, unknown fields always reject", {
  model <- r5_model_for_tests()
  catalog <- build_core_catalog(model)
  types <- sort(catalog$resource_type[!catalog$abstract])
  expect_length(types,158L)
  report <- vector("list",length(types))
  for (i in seq_along(types)) {
    type <- types[[i]]
    metadata <- build_core_elements(model,type)
    prefix <- paste0(type,".")
    d <- metadata$elements[startsWith(metadata$elements$path,prefix) &
      !grepl(".",substring(metadata$elements$path,nchar(prefix)+1L),fixed=TRUE),,drop=FALSE]
    root_required <- d$path[d$min > 0L & d$path != paste0(type,".id")]
    probe <- list(resourceType=type,id="DEMO-systematic")
    minimal <- build_r5_inspect(model,probe,preview=TRUE)
    expect_identical(minimal$resource_type,type)
    expect_match(minimal$definition_fingerprint,"^sha256:[a-f0-9]{64}$")
    expect_identical(minimal$definition_fingerprint,metadata$fingerprint)
    if (length(root_required)) {
      expect_identical(minimal$status,"rejected",info=type)
      expect_identical(minimal$diagnostics$code,"minimum_cardinality",info=type)
      expect_null(minimal$resource)
    } else {
      expect_identical(minimal$status,"supported_subset",info=type)
      expect_identical(minimal$resource,probe)
    }
    unknown <- build_r5_inspect(model,c(probe,list(NotARealElement=TRUE)),preview=TRUE)
    expect_identical(unknown$status,"rejected",info=type)
    expect_identical(unknown$diagnostics$code,"unknown_element",info=type)
    expect_null(unknown$resource)
    # Supply a deliberately unsupported complex/precision-sensitive first
    # mandatory field, if any; unknown schemas are never guessed. Where all
    # immediate required fields are primitive/backbone, this probe is N/A.
    unsupported <- "not_applicable"
    for (j in which(d$min>0L & !d$choice & d$path != paste0(type,".id"))) {
      ts <- d$type_codes[[j]]
      if (length(ts)==1L && !is.na(ts) && !ts %in% c(fhirbuild:::.r5_primitive_types,"BackboneElement") &&
          is.na(d$content_reference[[j]]) &&
          !startsWith(ts,"http://hl7.org/fhirpath/System.")) {
        key <- substring(d$path[[j]],nchar(prefix)+1L)
        placeholder <- list(SyntheticPlaceholder=TRUE)
        if (d$max[[j]] != "1") placeholder <- list(placeholder)
        additional <- setNames(list(placeholder),key)
        un <- build_r5_inspect(model,c(probe,additional),preview=TRUE)
        expect_identical(un$status,"unsupported",info=type)
        expect_null(un$resource)
        unsupported <- un$diagnostics$code
        break
      }
    }
    generated <- r5_generate_required_probe(type, metadata$elements)
    assembled <- build_r5_inspect(model, generated, preview=TRUE)
    expect_true(assembled$status %in% c("supported_subset","unsupported","rejected"), info=type)
    if (assembled$status=="supported_subset") expect_identical(assembled$resource,generated)
    else expect_null(assembled$resource)
    report[[i]] <- data.frame(type=type, required_root_fields=length(root_required),
      generated_probe=assembled$status, generated_code=assembled$diagnostics$code,
      id_only=minimal$status, unknown_element=unknown$status,
      required_complex_probe=unsupported, stringsAsFactors=FALSE)
  }
  result <- do.call(rbind,report)
  # Evidence in plain CI log, not a redistributed schema or FHIR instances.
  cat("\nR5 exact catalog systematic probes (not valid or complete resources):\n")
  write.table(result, file="", sep=",", row.names=FALSE, quote=TRUE)
  cat("\nR5 distinct types inspected:",nrow(result),"\n")
  print(table(result$id_only)); print(table(result$required_complex_probe)); print(table(result$generated_probe))
  expect_equal(sum(result$unknown_element=="rejected"),158L)
})
