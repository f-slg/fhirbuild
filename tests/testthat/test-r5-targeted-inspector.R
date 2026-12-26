r5_targeted_model <- function() {
  skip_if_not_installed("fhircore")
  directory <- Sys.getenv("FHIRBUILD_R5_INSPECTION_DIRECTORY")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!nzchar(directory) || !nzchar(pin), "exact local R5 model required")
  build_core_model(directory, "5.0.0", pin, max_cached = 8L)
}
test_that("targeted CodeableReference, TriggerDefinition, Money and Quantity exact integer fixtures", {
  model <- r5_targeted_model()
  med <- list(resourceType="MedicationRequest", id="DEMO-rx", status="active",
    intent="order", medication=list(concept=list(text="Synthetic")),
    subject=list(reference="Patient/DEMO-p"))
  mr <- med
  mr$medication <- list(reference=list(reference="Medication/DEMO-med",type="Medication"))
  event <- list(resourceType="EventDefinition",id="DEMO-event",status="active",
    trigger=list(list(type="named-event",name="DEMO-trigger")))
  pay <- list(resourceType="PaymentNotice",id="DEMO-payment",status="active",
    created="2000-01-01T00:00:00Z",recipient=list(reference="Organization/DEMO-org"),
    amount=list(value=1L,currency="USD"))
  obs <- list(resourceType="Observation",id="DEMO-o",status="final",
    code=list(text="Synthetic"),valueQuantity=list(value=2L,unit="mg",
      system="http://unitsofmeasure.org",code="mg"))
  cases <- list(med,mr,event,pay,obs)
  for (case in cases) {
    out <- build_r5_inspect(model,case,preview=TRUE,datatypes=TRUE,
                            advanced=TRUE,integer_decimal=TRUE)
    expect_identical(out$status,"supported_subset",info=case$resourceType)
    expect_identical(out$resource,case)
    expect_true("wire_precision_not_evaluated" %in% out$conformance)
    expect_true("FHIRPath_invariants_not_evaluated" %in% out$conformance)
  }
  expect_identical(build_r5_inspect(model,med,datatypes=TRUE)$status,"unsupported")
  expect_identical(build_r5_inspect(model,pay,datatypes=TRUE,advanced=TRUE)$diagnostics$code,
                   "integer_decimal_opt_in_required")
  expect_error(build_r5_inspect(model,pay,advanced=TRUE),class="fhirbuild_model_error")
  expect_error(build_r5_inspect(model,pay,datatypes=TRUE,integer_decimal=TRUE),class="fhirbuild_model_error")
  expect_type(build_r5_inspect(model,pay,preview=TRUE,datatypes=TRUE,
    advanced=TRUE,integer_decimal=TRUE)$resource$amount$value,"integer")

  negative <- list()
  add <- function(x, code) {negative[[length(negative)+1L]] <<- list(x=x,code=code)}
  both <- med; both$medication$reference <- list(reference="Medication/DEMO-med")
  add(both,"codeable_reference_exclusive_member_required")
  none <- med; none$medication <- list(id="DEMO-code")
  add(none,"codeable_reference_exclusive_member_required")
  incorrect <- mr; incorrect$medication$reference <- list(reference="Binary/DEMO-b")
  add(incorrect,"reference_target_mismatch")
  abs <- mr; abs$medication$reference <- list(reference="https://example.invalid/Medication/DEMO-med")
  add(abs,"reference_form_not_supported")
  invalid <- med; invalid$medication$concept <- list(coding=list(list(code=TRUE)))
  add(invalid,"primitive_subset_mismatch")
  ext <- med; ext$medication$concept$extension <- list(list(url="urn:demo"))
  add(ext,"extensions_contained_or_rules_not_evaluated")
  timing <- event; timing$trigger[[1L]]$timingDate <- "2000-01-01"
  # Actual R5 has timingDate as a possible Timing choice.
  add(timing,"trigger_payload_not_evaluated")
  wrong <- event; wrong$trigger[[1L]]$type <- "periodic"
  add(wrong,"synthetic_named_trigger_only")
  wrong <- event; wrong$trigger[[1L]]$name <- "not-synthetic"
  add(wrong,"synthetic_named_trigger_only")
  for (bad in list(1.0,0.1,NA_integer_,Inf,-1L,"1",c(1L,2L))) {
    bad_money <- pay; bad_money$amount$value <- bad
    add(bad_money,"exact_nonnegative_r_integer_required")
    bad_quantity <- obs; bad_quantity$valueQuantity$value <- bad
    add(bad_quantity,"exact_nonnegative_r_integer_required")
  }
  curr <- pay; curr$amount$currency <- "usd"
  add(curr,"currency_lexical_subset_required")
  absent <- pay; absent$amount$value <- NULL
  add(absent,"exact_nonnegative_r_integer_required")
  comp <- obs; comp$valueQuantity$comparator <- "<"
  add(comp,"quantity_precision_not_evaluated")
  for (n in negative) {
    actual <- build_r5_inspect(model,n$x,preview=TRUE,datatypes=TRUE,
      advanced=TRUE,integer_decimal=TRUE)
    expect_identical(actual$diagnostics$code,n$code)
    expect_null(actual$resource, info=n$code)
    expect_false(actual$structural_checks_complete,info=n$code)
  }
})

r5_targeted_generate <- function(type, elements, resource_types, advanced = FALSE) {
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
  if (advanced) complex_values <- c(complex_values,list(
    CodeableReference=list(concept=list(text="Synthetic")),
    TriggerDefinition=list(type="named-event",name="DEMO-trigger"),
    Money=list(value=1L,currency="USD")
  ))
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


test_that("all 158 R5 types retain previous coverage, with exact remaining blocker attribution", {
  model <- r5_targeted_model()
  catalog <- build_core_catalog(model)
  types <- sort(catalog$resource_type[!catalog$abstract])
  prior <- read.csv("fixtures/r5-complex-baseline.csv",stringsAsFactors=FALSE)
  expect_identical(sort(prior$type),types)
  out <- vector("list",length(types))
  for (i in seq_along(types)) {
    ty <- types[[i]]
    metadata <- build_core_elements(model,ty)
    old_fixture <- r5_targeted_generate(ty, metadata$elements, types,advanced=FALSE)
    old <- build_r5_inspect(model,old_fixture,datatypes=TRUE,preview=TRUE)
    expect_identical(old$status,prior$generated_complex_probe[match(ty,prior$type)],info=ty)
    new_fixture <- r5_targeted_generate(ty,metadata$elements,types,advanced=TRUE)
    new <- build_r5_inspect(model,new_fixture,preview=TRUE,datatypes=TRUE,
                           advanced=TRUE,integer_decimal=TRUE)
    expect_true(new$status %in% c("supported_subset","rejected","unsupported"),info=ty)
    if (old$status=="supported_subset") expect_identical(new$status,"supported_subset",info=ty)
    if (new$status=="supported_subset") expect_identical(new$resource,new_fixture)
    else expect_null(new$resource)
    if (old$status=="unsupported") {
      expect_false(is.na(old$diagnostics$datatype))
      expect_null(old$resource)
    }
    out[[i]] <- data.frame(type=ty,prior=old$status,
      prior_blocker_path=if (old$status=="unsupported") old$diagnostics$path else "",
      prior_blocker_datatype=if (old$status=="unsupported") old$diagnostics$datatype else "",
      new_status=new$status,
      new_blocker_path=if (new$status!="supported_subset") new$diagnostics$path else "",
      new_blocker_datatype=if (new$status!="supported_subset") new$diagnostics$datatype else "",
      new_code=new$diagnostics$code,
      stringsAsFactors=FALSE)
  }
  result <- do.call(rbind,out)
  cat("\nR5 targeted generated checks (not conformance):\n")
  write.table(result,file="",sep=",",row.names=FALSE,quote=TRUE)
  print(base::table(result$prior,result$new_status))
  cat("Newly supported generated structural subsets:",
      sum(result$prior=="unsupported" & result$new_status=="supported_subset"),"\n")
  expect_equal(nrow(result),158L)
  expect_equal(sum(result$prior=="unsupported"),14L)
  expect_gt(sum(result$prior=="unsupported" & result$new_status=="supported_subset"),0L)
})
