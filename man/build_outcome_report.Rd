\name{build_outcome_report}
\alias{build_outcome_report}
\title{Intake an exact caller-pinned R4 offline validation evidence record}
\usage{build_outcome_report(bundle, outcome, manifest, expected_manifest_sha256)}
\arguments{
\item{bundle}{Raw bytes of a bounded synthetic R4 collection Bundle.}
\item{outcome}{Raw literal JSON bytes of the supplied OperationOutcome.}
\item{manifest}{Raw literal JSON record linking exact input and outcome digests,
R4 model manifest, validator identity and configuration fingerprint.}
\item{expected_manifest_sha256}{Independently reviewed lowercase hex SHA-256
of the exact manifest bytes (no prefix).}
}
\description{Checks a restricted evidence contract, not execution of a
validator. No file paths, external service, network or commands. The graph
gate inspects literal local references for supported resource types and a
fixed synthetic REST identity root. The issue severity and code binding
are checked, preserving every parsed issue and original outcome bytes.
Unknown or malformed evidence refuses with a redacted structured error.}
\value{Local diagnostic list with state, graph state, severity counts,
issue indices and all original outcome information, graph reference ledger
where available and input/outcome/manifest provenance. Errors or an invalid
or unresolved graph quarantine, warnings require review, otherwise state
reports no fatal/error. None of these states authorizes clinical use.
A caller-pinned official artifact claim is not proof of validator execution,
authenticity, clinical conformance or permission to disclose diagnostics.}
\details{Contract and toy example in repository documentation. Maximum sizes:
4 MiB bundle, 1 MiB outcome, 16 KiB manifest, 1000 entries, 5000 issues,
48 nesting levels, 50000 parsed nodes. Only a bounded R4 collection with
DEMO-prefixed synthetic identities and fixed example.invalid fullUrls;
not general OperationOutcome or Bundle validation. No examples that access
files, network, real health records or official model packages.}
