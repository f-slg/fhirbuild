\name{build_core_model}
\alias{build_core_model}
\alias{build_core_observed}
\alias{build_core_catalog}
\alias{build_core_elements}
\title{Opt into the exact shared fhircore candidate for versioned model metadata}
\usage{
build_core_observed(version, candidate_sha)
build_core_model(directory, version, candidate_sha, max_cached = 8L)
build_core_catalog(model)
build_core_elements(model, resource)
}
\arguments{
\item{directory}{Authorized local flat extracted model package directory.}
\item{version}{Exact version in the shared candidate's observed model registry.}
\item{candidate_sha}{Required exact approved fhircore candidate commit SHA.}
\item{max_cached}{Bounded core cache count.}
\item{model}{Result of build_core_model.}
\item{resource}{Concrete resource type in the selected release.}
}
\value{Observed inventory, shared core model handle, catalog, or base element
metadata, respectively. No resource construction or profile validation.}
\description{Experimental optional candidate integration. The sole model reader
for this path is fhircore. Local input bytes must match the candidate observed
manifest pin. No downloads.}
\details{The caller must verify the exact source checkout before installation;
a recorded RemoteSha is checked when available. A source-installed package
does not independently attest the commit hash. DSTU1 supports only observed
legacy inventory; DSTU2, STU3, R4, R4B, R5 and R6 ballot snapshot support base
metadata lookup when exact pinned local bytes are supplied. No cross-release
construction, semantic conversion or clinical validation is implied.}
