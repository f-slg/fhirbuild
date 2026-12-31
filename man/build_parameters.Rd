\name{build_parameters}
\alias{build_parameters}
\title{Assemble a bounded synthetic R4 operation Parameters payload}
\usage{
build_parameters(model, parameters = list(), max_parameters = 1000L,
                 max_bytes = 1048576L)
}
\arguments{
\item{model}{A verified local R4 shared model handle from \code{build_core_model()}.}
\item{parameters}{An unnamed list of named parameter objects, each with name and
exactly one payload: a supported primitive choice, resource or part.}
\item{max_parameters}{Maximum total leaf and parent count, at most 1000.}
\item{max_bytes}{Maximum JSON output bytes, at most 1 MiB.}
}
\description{Builds a standalone operation payload, not a row resource or persistent
REST resource. Verifies the exact local R4 model and the parameter choice rule.
Only seven explicit primitive choices and the existing synthetic structural
embedded resource subset are supported. R4 nested parts are limited to one level.
This API deliberately does not accept root id, meta or version fields.}
\value{A list with FHIR version, model manifest fingerprint, resource, literal
JSON and diagnostic limitations. No OperationDefinition, clinical, profile,
terminology or reference resolution validation. Never executes an operation.}
\seealso{\code{build_core_model()}, \code{build_structural()}}
