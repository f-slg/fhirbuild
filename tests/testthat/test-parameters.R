test_that("verified R4 Parameters are separate bounded operation payloads", {
  pin <- Sys.getenv("FHIRBUILD_CORE_SHA")
  directory <- Sys.getenv("FHIRBUILD_CORE_DIRECTORY")
  release_directory <- Sys.getenv("FHIRBUILD_RELEASE_R4_DIRECTORY")
  skip_if(!nzchar(release_directory)&&(!nzchar(pin)||!nzchar(directory)),"exact local R4 model not provided")
  model <- if(nzchar(release_directory)) build_core_model(release_directory,"4.0.1",NULL,
    expected_manifest="sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245")
    else build_core_model(directory,"4.0.1",pin)
  p <- list(resourceType="Patient",id="DEMO-PARAM",active=TRUE,gender="unknown")
  params <- list(list(name="active",valueBoolean=TRUE),
    list(name="count",valueInteger=2L),list(name="filter",valueString="DEMO"),
    list(name="scope",valueCode="synthetic"),
    list(name="key",valueId="DEMO-ID"),list(name="url",valueUri="https://example.invalid/fhir"),
    list(name="date",valueDate="2000-02-29"),
    list(name="items",part=list(list(name="a",valueString="A"),list(name="b",valueInteger=0L))),
    list(name="resource",resource=p))
  result <- build_parameters(model,params)
  expect_identical(result$resource,list(resourceType="Parameters",parameter=params))
  expect_identical(jsonlite::parse_json(result$json,simplifyVector=FALSE),result$resource)
  expect_identical(result$model_manifest,model$manifest_fingerprint)
  expect_false(any(c("id","meta","version") %in% names(result$resource)))
  expect_identical(build_parameters(model)$json,'{"resourceType":"Parameters"}')
  expect_error(build_parameters(model,list(list(valueString="x"))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a"))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueString="x",resource=p))),
               class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueString="x",valueBoolean=TRUE))),
               class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",part=list()))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",part=list(list(name="b",part=list(list(name="c",valueString="x"))))))),
               class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueBoolean="true"))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueInteger=1.5))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueDate="2023-02-29"))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",valueDecimal=2.1))),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",resource=list(resourceType="Unknown",id="DEMO-X")))),
               class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",resource=list(resourceType="Patient",id="not-demo")))),
               class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,params,max_parameters=2),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,params,max_bytes=50),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(a=params[[1]])),class="fhirbuild_parameters_error")
  expect_error(build_parameters(model,list(list(name="a",name="b",valueString="x"))),class="fhirbuild_parameters_error")
  expect_error(build_mapping("Parameters",c(id="id")),class="fhirbuild_mapping_error")
  expect_error(build_parameters(list(version="4.0.1")),class="fhirbuild_parameters_error")
})
