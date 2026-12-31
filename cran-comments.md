# First-release preflight (proposed 0.2.0; NOT a submission)

Do not upload to CRAN before the maintainer approves the release and the
gates below are closed.

## Package and dependencies

Pure R. Imports: fhirviews, jsonlite. Suggests: testthat, digest, xml2 and
fhircore. The Rust source in `rust/` is excluded from the package. Nothing is
downloaded, compiled or sent during installation, examples or tests.

## Source

This version joins proposal `5daf912` with the later corrections of `main`
listed in NEWS. The CI runs cited in `CRAN-PREFLIGHT.md` and `docs/EVIDENCE.md`
belong to that proposal and do not cover this source.

## Test environments

- Local Linux, R release, `R CMD check --as-cran` with fhirviews 0.6.0 and with
  its development version: 1 NOTE (New submission; suggested package fhircore
  not on CRAN).
- Pending for this source: Windows, macOS, R-devel and R 4.1.

## Outstanding gates

- fhircore 0.1.0 must be on CRAN first.
- Written HL7 permission for the use of "FHIR" in the package name.
- Maintainer approval of the final source package and repeated checks.
