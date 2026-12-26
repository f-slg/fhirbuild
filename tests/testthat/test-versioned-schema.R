test_that("complete R4/R5 discovery matches exact independently audited type sets", {
  paths <- c("4.0.1"=Sys.getenv("FHIRBUILD_R4_ARCHIVE"),"5.0.0"=Sys.getenv("FHIRBUILD_R5_ARCHIVE"))
  skip_if(any(!nzchar(paths)), "Exact model archives not explicitly provided")
  expected <- utils::read.csv(testthat::test_path("fixtures", "model-expected-r4-r5.csv"),
                             stringsAsFactors = FALSE)
  code <- function(e) tryCatch(force(e), fhirbuild_model_error = function(e) e$code)
  for (v in names(paths)) {
    schema <- build_model_schema(v, paths[[v]])
    expect_identical(schema$version, v)
    e <- expected[expected$version == v, c("resource_type","abstract","category")]
    e <- e[order(e$resource_type, method="radix"),]
    row.names(e) <- NULL
    expect_identical(schema$catalog[,names(e)], e)
    concrete <- e$resource_type[!e$abstract]
    expect_length(concrete, if (v == "4.0.1") 146L else 158L)
    expect_identical(names(schema$fields), concrete)
    expect_identical(sort(e$resource_type[e$category=="special_payload"]),
                     c("Binary","Bundle","Parameters"))
    expect_identical(schema$catalog$resource_type[schema$catalog$construction_support=="limited_subset"],
                     c("Observation","Patient"))
    # Query every concrete type, checking metadata integrity, cardinality,
    # exact resource paths and choice expansion without claiming validation.
    for (r in concrete) {
      d <- build_schema_fields(schema, r)
      expect_true(nrow(d) > 0L, info=r)
      expect_true(all(d$resource_type == r), info=r)
      expect_false(anyDuplicated(d$field) > 0L, info=r)
      expect_true(all(d$path == paste0(r, ".", d$field)), info=r)
      expect_true(all(d$min >= 0L & d$required == (d$min > 0L)), info=r)
      expect_true(all(d$max == "*" | grepl("^[0-9]+$",d$max)), info=r)
      expect_true(all(nzchar(d$choice_names[d$choice])), info=r)
      expect_true(all(!nzchar(d$choice_names[!d$choice])), info=r)
    }
    for (r in e$resource_type[e$abstract])
      expect_identical(code(build_schema_fields(schema,r)),"abstract_resource")
    expect_identical(code(build_schema_fields(schema,"NotFHIR")),"unknown_resource")
    obs <- build_schema_fields(schema,"Observation")
    choice <- obs[obs$field=="value[x]",]
    expect_identical(grepl("valueAttachment",choice$choice_names,fixed=TRUE), v=="5.0.0")
    status <- obs[obs$field=="status",]
    expect_identical(status$min, 1L)
    expect_identical(status$max, "1")
    expect_identical(status$binding_strength, "required")
    bundle <- build_schema_fields(schema,"Bundle")
    expect_true("entry" %in% bundle$field)
    expect_identical(bundle$max[bundle$field=="entry"], "*")
    binary <- build_schema_fields(schema,"Binary")
    expect_identical(binary$min[binary$field=="contentType"], 1L)
    expect_true("parameter" %in% build_schema_fields(schema,"Parameters")$field)
    message("Exact official ",v," concrete types=",length(concrete),
            "; top-level fields=",sum(schema$catalog$top_level_field_count,na.rm=TRUE))
  }
})
