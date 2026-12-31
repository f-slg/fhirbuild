\name{build_model_schema}
\alias{build_model_schema}
\alias{build_schema_fields}
\title{Discover the official concrete base resource schema and top-level fields}
\usage{
build_model_schema(version, model_archive)
build_schema_fields(schema, resource)
}
\arguments{
\item{version}{Exact model version 4.0.1 or 5.0.0.}
\item{model_archive}{Local exact official core tarball, verified by SHA-256.}
\item{schema}{Result of build_model_schema.}
\item{resource}{Concrete base FHIR resource type.}
}
\value{build_model_schema returns version, package/hash provenance and a catalog
including abstract and concrete types; concrete resources have top-level
field metadata. build_schema_fields returns a data.frame for one concrete type.}
\description{Discovery and schema metadata only, not general resource construction
or profile validation. Bundle, Binary and Parameters are special payloads.}
\details{The API reads the verified local archive once, extracts flat base model
definitions and identifies canonical resource specializations. For each concrete
resource, reports top-level paths, min/max, required/choice, raw and normalized type
codes, choice names, profiles and reference target profiles, content reference,
binding metadata and modifier flag. Multi-values are separated by vertical bar.
Abstract and unknown resources fail closed. No nested schema validation or downloads.}
