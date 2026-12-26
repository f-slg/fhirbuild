\name{build_structural}
\alias{build_structural}
\title{Assemble a bounded synthetic resource using explicit shared base structure}
\usage{
build_structural(model, resource, strict = TRUE)
}
\arguments{
\item{model}{Shared core model handle opened by build_core_model; exact R4/R5 or restricted additional releases.}
\item{resource}{Named R list or a literal JSON object of a synthetic resource
with explicit DEMO- logical id.}
\item{strict}{If TRUE, first structural violation throws a structured error.
If FALSE, returns rejected diagnosis and no partial resource.}
}
\value{Accepted resource, exact model version/manifest, and diagnostic table
distinguishing checked gates and unexamined semantics; or rejection with no resource.}
\description{Experimental explicit synthetic structural subset for Patient,
Observation, Encounter, Immunization, Organization and DiagnosticReport.
Additional DSTU2/STU3/R4B/R6 snapshot release-specific gates allow only Patient and Observation fields. R6 is experimental. Uses the shared version-specific base snapshot paths, required/cardinality and
concrete choice types, including selected nested BackboneElement paths.
This is not a general FHIR validator.}
\details{Supports selected primitive and explicitly constrained Coding,
CodeableConcept, HumanName, Identifier, Quantity, Period, Reference shapes.
Reference checks relative synthetic target type only, never resolution.
Unknown fields, extensions and unsupported types fail closed. Explicit local
status/gender gates are version-aware but terminology expansion, profiles,
invariants, lexical decimal precision, signatures and clinical validation
are not evaluated. No downloads, network or real data.}
