test_that("candidate pin is explicit", {
  expect_error(build_core_observed("4.0.1","wrong"),class="fhirbuild_model_error")
})

test_that("shared core candidate introspects exact official release without duplicate parser", {
  v <- Sys.getenv("FHIRBUILD_CORE_VERSION")
  directory <- Sys.getenv("FHIRBUILD_CORE_DIRECTORY")
  archive <- Sys.getenv("FHIRBUILD_CORE_ARCHIVE")
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  skip_if(!nzchar(v) || !nzchar(directory) || !nzchar(pin), "candidate lane not configured")
  stopifnot(requireNamespace("fhircore",quietly=TRUE))
  model <- build_core_model(directory,v,pin,max_cached=2L)
  catalog <- build_core_catalog(model)
  observed <- build_core_observed(v,pin)
  expect_identical(model$version,v)
  fields <- c("resource_type","abstract","category")
  order_rows <- function(x) {
    x <- x[order(x$resource_type,method="radix"),fields]
    row.names(x) <- NULL
    x
  }
  expect_identical(order_rows(catalog),order_rows(observed))
  concrete <- sort(catalog$resource_type[!catalog$abstract],method="radix")
  prior <- if (v %in% c("4.0.1","5.0.0")) build_model_schema(v,archive) else NULL
  count <- 0L
  for (r in concrete) {
    el <- build_core_elements(model,r)
    expect_identical(el$resource_type,r)
    expect_identical(el$version,v)
    expect_identical(el$validation,"not_performed")
    expect_true(nrow(el$elements)>0L)
    count <- count+nrow(el$elements)
    if (!is.null(prior)) {
      # Contrast all direct fields in both actual model releases against the
      # previously independently verified archive reader. Production path
      # delegates entirely; the old reader is only parity oracle here.
      x <- el$elements
      direct <- x[startsWith(x$path,paste0(r,".")) &
        !grepl(".",substring(x$path,nchar(r)+2L),fixed=TRUE),]
      expected <- build_schema_fields(prior,r)
      expect_identical(direct$path,expected$path)
      expect_identical(direct$min,expected$min)
      expect_identical(direct$max,expected$max)
      expect_identical(direct$choice,expected$choice)
      expect_identical(vapply(direct$type_codes,paste,character(1),collapse="|"),expected$raw_types)
    }
  }
  for (r in catalog$resource_type[catalog$abstract])
    expect_error(build_core_elements(model,r))
  expect_error(build_core_elements(model,"NotFHIR"))
  expect_lte(fhircore::core_model_cache_info(model$handle)$entries,2L)
  if (v=="4.0.1") {
    legacy <- build_core_observed("0.0.82",pin)
    expect_true(nrow(legacy)>0L)
    expect_error(build_core_model(directory,"0.0.82",pin),class="fhirbuild_model_error")
  }
  message("Shared core ", v, ": ", length(concrete),
          " concrete types; ", count, " base snapshot element rows, metadata only.")
})
