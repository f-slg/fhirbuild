\name{build_r5_inspect}
\alias{build_r5_inspect}
\title{Inspect a bounded structural subset of any pinned R5 resource type}
\usage{build_r5_inspect(model, resource, preview = FALSE, datatypes = FALSE,
  advanced = FALSE, integer_decimal = FALSE)}
\arguments{
  \item{model}{An exact R5 \code{fhirbuild_core_model} opened with
    \code{build_core_model()} using the verified shared core candidate and a
    locally extracted model matching its recorded manifest.}
  \item{resource}{A plain named R list containing exact \code{resourceType} and
    synthetic \code{id} beginning with DEMO-. Repeating elements are nonempty
    unnamed lists. Only synthetic inputs are intended. JSON text is not accepted.}
  \item{datatypes}{Logical opt-in for nine explicitly scoped complex datatypes.
    Requires the separately verified shared datatype candidate pin; no fallback.}
  \item{advanced}{Opt in to CodeableReference, named-event TriggerDefinition,
    and Money under the exact integer-only decimal contract. Requires datatype mode.}
  \item{integer_decimal}{Additional explicit opt in for Money/Quantity values
    provided as nonnegative scalar plain R integers (e.g. 1L), not R doubles,
    strings, arbitrary decimals or original wire lexemes. Requires advanced mode.}
  \item{preview}{Logical opt-in. Return the unchanged input only when every
    encountered field is in the checked structural subset. Default FALSE.}
}
\value{A diagnostic list including exact version and model fingerprints,
  status (\code{supported_subset}, \code{rejected}, or \code{unsupported}),
  checked nodes, required root fields, explicit conformance exclusions and
  either NULL or an unchanged synthetic structural preview. No partial output
  on rejection or unsupported fields. Invalid model pins raise an error.}
\description{
  Uses the public shared fhircore base element API; no separate schema reader.
  Any concrete R5 inventory name can be inspected, including special payload
  types. This does not mean all inputs or resources can be assembled.
  Checks immediate mandatory cardinalities, known field/choice names and
  selected primitive lexical subsets. BackboneElement paths recurse only
  where the exact snapshot is unambiguous.
}
\details{
  Without datatype mode, all complex datatypes remain unsupported. With datatype
  mode, exact local metadata for Identifier, HumanName, Coding, CodeableConcept,
  Period, Address, Reference, Quantity metadata and Attachment metadata are
  inspected recursively. Reference requires a relative synthetic concrete type
  and exact base target profiles; there is no resolution. Attachment data, URL,
  size and hash remain unsupported. Quantity numeric values remain unsupported
  unless both advanced and integer_decimal modes are selected, and then only
  exact nonnegative scalar plain R integers are accepted. Money requires this
  contract and a three-uppercase-letter currency lexical subset; no currency
  terminology is verified. CodeableReference supports exactly one concept or
  relative Reference, never claims equivalence between both. Named-event
  TriggerDefinition accepts only a synthetic name and type, never evaluates or
  executes a trigger. Other complex datatypes, unresolved content reuse, profiled types, primitive
  extension siblings, extensions, contained resources and precision-sensitive
  numeric types are fail-closed unsupported when supplied. Bounds are 256
  object fields, 100 array elements, 4096 total traversal nodes, depth 12,
  64 KiB per text scalar and 1 MiB cumulative text. The API accepts a plain R
  object, not JSON, and does not assert preservation of original wire bytes.
  No terminology, reference resolution, FHIRPath invariant engine, full
  lexical grammar, profile validator or clinical conformance is implemented.
  A supported subset preview is explicitly not a validated FHIR instance and
  must not be sent to a server by assuming it is valid. Use an independent
  conformance validator and institutional review before deployment. The
  package uses trusted local models and an in-process handle, not a sandbox
  for adversarial R objects or untrusted package code.
}
