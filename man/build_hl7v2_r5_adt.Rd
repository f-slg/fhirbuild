\name{build_hl7v2_r5_adt}
\alias{build_hl7v2_r5_adt}
\title{Preview a synthetic HL7 v2.5.1 A01 admission in FHIR R5}
\usage{
build_hl7v2_r5_adt(message, model, runner, runner_sha256, target = "5.0.0")
}
\arguments{
\item{message}{Synthetic ER7 A01 text or raw bytes within the existing ADT scope.}
\item{model}{Exact verified local R5 candidate core model from build_core_model.}
\item{runner}{Explicit trusted local native runner for the existing ADT intermediate.}
\item{runner_sha256}{Required approved lowercase SHA-256 hex of the runner.}
\item{target}{Exactly 5.0.0. Other target versions are refused.}
}
\description{Experimental one-event preview. Uses the independently checked
R4 synthetic ADT adapter as a local intermediate and transforms only an
admitted A01/I event with in-progress IMP status/class into the R5
Encounter.class repeated CodeableConcept shape. Patient and encounter
identity and local subject reference are preserved. A04 and arbitrary
HL7 v2/R4 to R5 conversion are outside scope. No network or server write.}
\value{List containing original bytes and SHA-256, intermediate and target
hashes, explicit mapping/omission ledger, exact model and provider provenance,
synthetic R5 collection Bundle and literal JSON, per-resource structural
subset diagnostics and explicit closed two-resource graph result. No
target result on rejection. Official validator and clinical checks are not
executed.}
\details{A model-specific structural subset plus explicit local graph
does not prove full FHIR conformance, terminology, profiles, invariants,
clinical validity or normative HL7 v2-to-FHIR IG equivalence. The package
does not fetch models, install runners or submit transactions. Existing
R4 API remains unchanged. Use only synthetic inputs and independently
approved runner bytes.}
