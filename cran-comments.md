# Draft CRAN comments — first release of fhirbuild 0.2.0 (not submitted)

Prepared 2026-12-27 UTC for maintainer review. This is not an authorization
to submit. The exact source candidate is
`5daf912fe55df48e7f20b7c8cda103540d83495c`; do not replace it with the
default branch or later development/QA branch tips. Previous draft:
[original comments at frozen source](https://github.com/f-slg/fhirbuild/blob/5daf912fe55df48e7f20b7c8cda103540d83495c/cran-comments.md).

## R CMD check results

Fresh ordinary source packages, checked with `R CMD check --as-cran`
(including the PDF manual; HTML validation as runner tools permitted):

| Platform | R version | Errors | Warnings | Notes | Exact run/job |
|---|---|---:|---:|---:|---|
| Linux x86_64 Ubuntu 26.04.1 | release 4.6.2 | 0 | 0 | 1 | [52034948961 / 160890065203](https://github.com/f-slg/fhirbuild/actions/runs/52034948961/job/160890065203) |
| Linux x86_64 Ubuntu 26.04.1 | devel 2026-12-25 r91158 | 0 | 0 | 1 | [52034948961 / 160890065917](https://github.com/f-slg/fhirbuild/actions/runs/52034948961/job/160890065917) |
| macOS ARM64 Tahoe 26.7.3 | release 4.6.2 | 0 | 0 | 0 | [52035268833 / 160891076267](https://github.com/f-slg/fhirbuild/actions/runs/52035268833/job/160891076267) |
| Windows Server 2022 x64 UCRT | release 4.6.2 | 0 | 0 | 0 | [52035804978 / 160892827899](https://github.com/f-slg/fhirbuild/actions/runs/52035804978/job/160892827899) |

Linux NOTE: HTML validation skipped because runner did not have the `tidy`
command. Both Linux PDF manual checks and installed package examples/tests
passed. macOS/Windows full checks explicitly had both PDF and HTML manuals
OK. Prior macOS NOTE was an old HTML Tidy installation, corrected via
tidy-html5. Windows setup-only retries corrected TinyTeX `tlmgr.bat` path,
explicit CRAN mirror and shell quoting by using an R inspection script file.
All four completed lanes checked precisely the same frozen source, not QA
workflow files. No manual fallback was used in the final Windows pass.

Dependencies: published `fhirviews` 0.5.1, `jsonlite`, CRAN test/optional
dependencies and ordinary locally built proposed `fhircore` 0.1.0 source
`af19c2e66c9910ada47d05b273dc464cea5b518f` (no RemoteSha), with
`_R_CHECK_FORCE_SUGGESTS_=true`. Actual CRAN release of fhircore is still
pending; checks do not establish all dependencies downloadable from CRAN.
Remote incoming checks disabled (`_R_CHECK_CRAN_INCOMING_REMOTE_=false`);
GitHub-hosted runner setup may access the network. No external models,
historical Profile or optional runner supplied for ordinary source checks.
Tests requiring these inputs intentionally skip when absent. No public
package requires automatic Rust compilation, network downloads or licensed
terminology data at installation, checking or usage. Optional native
experiment remains outside the tarball. No real patient data.

Previous Linux source preflight, model adapter and known 0.6.0 exact-source
integration are separately documented in the
[preflight report](https://github.com/f-slg/fhirbuild/blob/5daf912fe55df48e7f20b7c8cda103540d83495c/CRAN-PREFLIGHT.md)
and [final five-source freeze](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md).
They are not new evidence that 0.6.0 is published. fhirviews was not edited
or tested from a new repository workflow during this preflight.

## Before using this draft as final comments

Resolve actual fhircore availability on CRAN, rerun ordinary dependency
resolution from CRAN including Suggests, execute full remote incoming
checks with current HTML Tidy, and verify name/trademark permission, maintainer
approval, ownership/rights and final archive. No CRAN, Winbuilder or external
submission was initiated. See `docs/FIRST-RELEASE-020-CHECKLIST.md`.
