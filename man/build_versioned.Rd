\name{build_versioned}
\alias{build_versioned}
\title{Construct a limited resource against a pinned local FHIR model}
\usage{
build_versioned(resource, fields, version, model_archive)
}
\arguments{
\item{resource}{Resource type. Only Patient and Observation are enabled.}
\item{fields}{Named list of explicit top-level elements and synthetic DEMO- logical id.}
\item{version}{Exact FHIR version, either 4.0.1 or 5.0.0.}
\item{model_archive}{Path to the locally supplied official exact core package
tarball. The complete archive SHA-256 is verified; no downloads occur.}
}
\value{A list containing exact version, package, model archive SHA-256, scope
and constructed resource.}
\description{Experimental structural constructor for synthetic resources using
the explicitly selected local base StructureDefinition snapshot. It checks
top-level required elements, cardinalities and choice names and a restricted
primitive/text-only CodeableConcept type subset.}
\details{Requires optional digest. Does not validate profiles, terminology,
invariants, arbitrary nested datatypes, references, source transformations,
or clinical conformance. Unsupported versions, resource types, model bytes
and field types fail closed. No FHIR model is downloaded or bundled.}
