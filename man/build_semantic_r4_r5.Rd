\name{build_semantic_r4_r5}
\alias{build_semantic_r4_r5}
\title{Review a narrow synthetic Patient or Observation R4/R5 semantic conversion}
\usage{
build_semantic_r4_r5(
  resource_json, source_model, target_model, from_version, to_version,
  source_scope, target_scope = source_scope, strict = TRUE
)
}
\arguments{
\item{resource_json}{Literal single JSON object, UTF-8 character scalar or raw
bytes, no file or URL interpretation, at most 1 MiB.}
\item{source_model,target_model}{Exact shared \code{build_core_model()} handles.}
\item{from_version,to_version}{Explicit opposite versions 4.0.1 and 5.0.0.}
\item{source_scope,target_scope}{Explicit equal local source namespaces;
rebasing and reference resolution are not supported.}
\item{strict}{TRUE raises \code{fhirbuild_semantic_error} with a result ledger
for refusal; FALSE returns the rejected result. Neither emits a partial resource.}
}
\value{
List with accepted, resource_json (unchanged wire or NULL), source and target
fingerprints, exact model provenance, and loss_ledger. No parsed R numeric
resource is returned.
}
\description{
Exact input JSON wire is returned only when every supplied field belongs to
a separately reviewed equivalent subset and both exact shared base model
handles pass the structural gate. No general FHIR converter is claimed.
}
\details{
This is a synthetic same-scope R4/R5 migration experiment for Patient and
Observation only. It permits a deliberately reviewed subset of identical
wire fields, checks explicit source and target model versions, and rejects
all unreviewed fields, modifier extensions, target changes, and precision
forms beyond the bounded numeric subset. Decimal wire lexemes are preserved
without R numeric reserialization. No reference resolution, code translation,
patient identity equivalence, full schema, FHIRPath invariant, profile,
or clinical validation is performed. Required exact model archives are
provided by the caller; nothing is downloaded by this function.
}
