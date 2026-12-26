# All values are synthetic. No server interaction.
library(fhirbuild)
patient <- build_source(
  data.frame(patient_id = "demo-p1"),
  build_mapping("Patient", fields = c(id = "patient_id"))
)
obs <- build_source(
  data.frame(observation_id = "demo-o1", patient_id = "demo-p1",
             weight = "72.00"),
  build_mapping("Observation",
    fields = c(id = "observation_id",
      "subject.reference" = "patient_id",
      "valueQuantity.value" = "weight"),
    constants = list(status = "final",
      "code.coding[0].system" = "http://loinc.org",
      "code.coding[0].code" = "29463-7", "valueQuantity.unit" = "kg"),
    references = c("subject.reference" = "Patient"))
)
graph <- build_graph(list(patients = patient, observations = obs))
print(graph)
print(build_manifest(graph))
cat(build_bundle_json(graph, "collection", base_url = "https://example.invalid/fhir"), "\n")
