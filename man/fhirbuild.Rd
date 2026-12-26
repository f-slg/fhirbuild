\name{fhirbuild}
\alias{build_mapping}
\alias{build_source}
\alias{build_graph}
\alias{build_manifest}
\alias{build_resources}
\alias{build_bundle_json}
\alias{build_write}
\alias{build_capabilities}
\alias{build_fields}
\alias{build_codes}
\alias{build_check}
\title{Construct and inspect linked FHIR R4 resource graphs}
\description{
Declare explicit resource mappings from columns and constants, build a graph
of linked resources locally, and inspect identities and literal references
before serialization. Resource construction uses the fhirviews engine,
with capabilities discovered at runtime.
}
\usage{
build_capabilities()
build_fields(resource, depth = 2, required = FALSE)
build_codes(resource, field)
build_check(data, mapping, max_errors = 100)
build_mapping(resource, fields = character(), constants = list(),
              references = character())
build_source(data, mapping)
build_graph(sources, reference_policy = c("closed", "allow_external"))
build_manifest(graph)
build_resources(graph)
build_bundle_json(graph, type = c("collection", "transaction"),
                  base_url = NULL)
build_write(graph, path, format = c("ndjson", "collection", "transaction"),
            overwrite = FALSE, base_url = NULL)
}
\arguments{
\item{resource}{A resource type reported by \code{build_capabilities()}.}
\item{depth}{Nesting depth for upstream mapping field metadata.}
\item{required}{Logical; return only required fields in the upstream report.}
\item{field}{Upstream target field or object for required-binding code lookup.}
\item{max_errors}{Maximum number of upstream row-mapping diagnostics.}
\item{fields}{Named character vector whose names are FHIR JSON target
paths and whose values are source-column names.}
\item{constants}{Named list of fixed target values.}
\item{references}{Named character vector mapping a reference target path
to its expected FHIR resource type.}
\item{data}{A data frame with one resource per row and unique column names.}
\item{mapping}{An object returned by \code{build_mapping()}.}
\item{sources}{A uniquely named list of objects returned by
\code{build_source()}. Order of sources and rows determines output order.}
\item{reference_policy}{\code{"closed"} requires every literal reference to
resolve to a resource in the graph. \code{"allow_external"} records
missing relative targets and absolute HTTP(S) references without resolving
those targets over the network. Unsupported reference forms remain errors.}
\item{graph}{An object returned by \code{build_graph()}. Treat it as immutable.}
\item{type}{R4 Bundle type. Transaction mode prepares explicit PUT entries,
but does not send them.}
\item{base_url}{Explicit unversioned HTTP(S) identity root for non-empty
Bundle previews. Use a reserved demonstration host such as
\code{"https://example.invalid/fhir"} for synthetic tests. The URL is never
contacted. Not needed for NDJSON.}
\item{path}{A local file path in an existing directory.}
\item{format}{NDJSON or a collection/transaction Bundle JSON preview.}
\item{overwrite}{Logical; refuse an existing file unless explicitly true.}
}
\details{
With fhirviews 0.5.1 the seven supported resource types are reported as
\code{legacy}. Newer engines exposing resource capability metadata supply
\code{verified} and \code{general}, which are upstream test-evidence levels,
not independent clinical validity. \code{build_fields()}, \code{build_codes()}
and \code{build_check()} delegate to the optional public metadata APIs and
raise a capability error when unavailable. Bundle, Parameters and Binary are
not one-resource-per-row constructors.
The package verifies uniqueness of \code{resourceType/id} across source
groups and checks simple relative literal references in memory. Reused ids
across different resource types are permitted. Literal contained fragments
resolve within the host's scope, with no collisions between hosts. The
reference report provides context and resolved key. URI-valued fields do not
become graph links. It does not resolve identifier-only, URN, canonical or
versioned relative references; arbitrary absolute URLs are not verified.
The pinned development fhirviews 0.7 candidate reports 143 types, 19 verified
and 124 general. The package remains installable with the published dependency.
No FHIR R6 or HL7 v2 input conversion is provided in this version.
The graph is not a comprehensive FHIR validator. The dependency checks
structural mappings; profile invariants and terminology need an external
validator configured for the receiving environment.
Transaction previews assume that the receiving server supports client-assigned
ids and PUT; a PUT may replace an existing resource. No server requests,
automatic uploads or destructive write operations are performed.
Non-empty Bundle previews use an explicit RESTful root to build fullUrl
identities so relative references can resolve in the Bundle.
Resource JSON is serialized through fhirviews, retaining original decimal
lexemes where supplied as text. Logical ids and resource bodies may carry
sensitive data; manifests and files should be protected accordingly.
}
\value{
\code{build_capabilities()} returns the supported resource, evidence level,
engine version and metadata API; \code{build_fields()}, \code{build_codes()}
and \code{build_check()} return upstream metadata or diagnostic data frames.
\code{build_mapping()} returns a mapping object; \code{build_source()}
returns a source object; \code{build_graph()} returns a graph;
\code{build_manifest()} returns a list of resource and reference tables;
\code{build_resources()} returns a fhirviews resource collection;
\code{build_bundle_json()} returns JSON text; and \code{build_write()}
returns the file path invisibly.
}
\examples{
mapping <- build_mapping("Patient", fields = c(id = "person_id"))
graph <- build_graph(list(
  patients = build_source(data.frame(person_id = "demo-p1"), mapping)
))
build_manifest(graph)
build_bundle_json(graph, base_url = "https://example.invalid/fhir")
}
