\name{build_core_model}
\alias{build_core_model}
\alias{build_core_observed}
\alias{build_core_catalog}
\alias{build_core_elements}
\title{Use the shared verified local fhircore model provider}
\usage{
build_core_observed(version, candidate_sha = NULL)
build_core_model(directory, version, candidate_sha = NULL, max_cached = 8L,
                 expected_manifest = NULL)
build_core_catalog(model)
build_core_elements(model, resource)
}
\arguments{
\item{directory}{Authorized local flat extracted model package directory.}
\item{version}{Exact version in the shared model provider's observed registry.}
\item{candidate_sha}{NULL uses the exact installed supported release and checks the API contract;
otherwise the exact approved development candidate commit SHA is required.}
\item{max_cached}{Bounded core cache count.}
\item{expected_manifest}{Optional externally configured official model manifest fingerprint.
When given, must equal the installed provider's observed official pin.}
\item{model}{Result of build_core_model.}
\item{resource}{Concrete resource type in the selected release.}
}
\value{Observed inventory, shared core model handle, catalog, or base element
metadata, respectively. No resource construction or profile validation.}
\description{Optional release or explicit development candidate integration. The sole model reader
is fhircore. Local input bytes must match the pinned observed official manifest.
No downloads.}
\details{The release path needs the supported fhircore 0.1.0 and no RemoteSha.
For the development candidate verify the exact source checkout before installation;
a recorded RemoteSha is checked when available, but source installs do not attest Git provenance. DSTU1 supports only observed
legacy inventory; DSTU2, STU3, R4, R4B, R5 and R6 ballot snapshot support base
metadata lookup when exact pinned local bytes are supplied. No cross-release
construction, semantic conversion or clinical validation is implied.}
