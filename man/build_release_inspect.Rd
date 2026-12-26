\name{build_release_inspect}
\alias{build_release_inspect}
\title{Inspect bounded structural subsets of exact modern FHIR editions}
\usage{
build_release_inspect(model, resource, preview = FALSE, datatypes = FALSE,
                      advanced = FALSE, integer_decimal = FALSE)
}
\arguments{
\item{model}{A model from \code{build_core_model} with the exact verified
multirelease shared core candidate; local approved model manifest required.}
\item{resource}{Plain named R list with exact concrete resourceType and
synthetic DEMO- id. No JSON input or real clinical data.}
\item{preview}{Explicit opt-in to an unchanged synthetic list preview.}
\item{datatypes}{Opt in to the registered exact complex datatype subset.}
\item{advanced}{Additional release-aware CodeableReference, named-event
TriggerDefinition and modern Money scope, where the base datatype is
actually available. Requires datatype mode.}
\item{integer_decimal}{Additional explicit nonnegative plain R integer
scalar contract for supported Money/Quantity values. No R doubles or
arbitrary decimals, no original JSON lexical precision claim.}
}
\description{Shared structural walker for exact DSTU2, STU3, R4, R4B,
R5 and experimental R6 snapshot1 model catalogs. Reuse the same pinned
fhircore metadata API; no additional schema parser or reader.}
\value{Diagnostic list with exact edition, model/definition/datatype
fingerprints, scope, status and release stability; no partial output on
rejected or unsupported structures. \code{build_r5_inspect} remains the
R5-specific entry point.}
\details{
Exact release snapshot determines root fields, concrete choices and
cardinality. Legacy unresolved names/content references, profile and
aggregation/versioning constraints, unknown/ambiguous choices, extension
siblings and unsupported datatypes are not guessed. The scoped historical
DSTU2 Reference profile alternative logic requires explicit single base
target per entry; no custom profile or conjunction inference. STU3 uses
eventName in the named-event TriggerDefinition subset. The R6 edition is
an exact experimental snapshot, not an implementation of a future final
release. DSTU1 historical index is not supported.

Bounds and safety remain those of the R5 inspector. There is no clinical
validation, terminology binding engine, reference resolution, FHIRPath
invariant evaluation, complete primitive lexical grammar, general
version conversion or profile conformance. A supported_subset preview is
not a validated FHIR instance and should not be submitted to a server on
the basis of these checks.
}
