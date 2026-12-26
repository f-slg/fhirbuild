# CRAN submission comments — internal preflight draft, DO NOT SUBMIT

Proposed version 0.2.0. No CRAN submission has been made.

Prior exact integrated code checks: two Linux R release lanes, 8,451 assertion executions, both ordinary R CMD check without errors/warnings/notes. New source tarball and --as-cran status will be recorded from actual preflight CI.

Known blockers: optional fhircore source currently unpublished (exact development candidate staged for checks); shared adapter release pin and dependency sequence must be resolved. Product-name/trademark permission confirmation, CRAN incoming remote checks and final cross-platform review remain necessary. Optional Rust executable and source lab excluded from tarball; no auto install/build/fetch. Models and historical Profile supplied locally; no real patient data. Clinical/profile validation not claimed.

## Actual source-tarball preflight

[CI run 51983836247](https://github.com/f-slg/fhirbuild/actions/runs/51983836247) at exact preflight commit bccb2f098a7373959830ec9c2142cf2ea0dac35b: Linux R release 4.6.2 and R-devel 2026-12-25 r91158 both successfully built fhirbuild_0.2.0.tar.gz and ran R CMD check --as-cran --no-manual to **Status: OK** (0 errors, 0 warnings, 0 notes). Exact staged fhircore source and published fhirviews 0.5.1. Remote CRAN incoming checks explicitly disabled; no external model/runner supplied; tests with those optional prerequisites skipped intentionally. Tarball membership checked: no Rust, docs, workflows, preflight files or binaries. Tarballs not retained/uploaded; results are evidence, not a release. Release 48,411 bytes SHA-256 d4eec6ac314592718345826c6e1908ac4ead3720d7b06852b186aba44e9cb3d2; devel 48,414 bytes SHA-256 3e6f12f2d22758d0ebf6c2bcddfccb09a951c3c7b506ef6424394f39a05f8fa1. Different archive builds need not have identical wire hashes.

Earlier first run had one missing-pandoc NOTE on release and missing curl/libuv system headers on devel; corrected runner prerequisites only. Generic integrated candidate cross-platform R 4.1.3/Linux release/macOS release/Windows release checks also pass [run 51983660507](https://github.com/f-slg/fhirbuild/actions/runs/51983660507), not equivalent to --as-cran on those platforms. Remaining release gates are unchanged: actual upstream core release and revised released-version compatibility, confirmation of FHIR trademark permission, full remote incoming checks, final source review. No submission approval.
