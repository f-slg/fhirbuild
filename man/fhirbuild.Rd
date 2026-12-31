\name{fhirbuild}
\alias{build_mapping}
\alias{build_source}
\alias{build_graph}
\alias{build_manifest}
\alias{build_resources}
\alias{build_bundle_json}
\alias{build_write}
\title{Construct and inspect linked FHIR R4 resource graphs}
\description{
Declare explicit resource mappings from columns and constants, build a graph
of linked resources locally, and inspect identities and literal references
before serialization. Resource construction uses the published fhirviews engine.
}
\usage{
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
\item{resource}{One FHIR R4 resource type supported by the installed
fhirviews. Versions without a resource catalog support Patient, Observation,
Encounter, Condition, Immunization, Specimen and DiagnosticReport.}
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
The package verifies uniqueness of \code{resourceType/id} across source
groups and checks simple relative literal references in memory. Reused ids
across different resource types are permitted. It does not resolve
identifier-only references, URNs, or versioned relative references.
A \code{#id} reference is local to its host resource (resolution
\code{"contained"}). Within a contained resource, \code{#} points back to
the host (resolution \code{"container"}). Duplicate fragment ids in one host
and nested contained resources are rejected. An explicit \code{Reference.type}
must agree with relative and resolved fragment targets. The URI fields
\code{Immunization.education.reference}, \code{DetectedIssue.reference}
and \code{Expression.reference} remain in the resource without creating
graph edges.

HTTP(S) links and Bundle bases use a lexical authority check for ordinary
ASCII hosts or bracketed IPv6 literals, with an optional port from 1 to
65535. Credentials and backslashes are rejected. Bundle bases must also
omit queries, fragments and history segments. Bundle identities reject
whole \code{.} or \code{..} path segments because URL resolution would
remove them. URLs are not fully validated.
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
