# First-release checklist: fhirbuild 0.2.0 (not submitted)

The frozen source SHA is `5daf912fe55df48e7f20b7c8cda103540d83495c`.
This QA branch checks that exact checkout with `fhircore` proposed 0.1.0
source `af19c2e66c9910ada47d05b273dc464cea5b518f` installed from an ordinary
tarball and published fhirviews 0.5.1 only. No modification to runtime,
fhirviews repo, default branch, frozen source, tags/releases or CRAN.
The fresh archive hashes below are **not replacements** for the previously
frozen archive hash; timestamps/compression/platform build metadata differ.

## Observed fresh build checks

| Lane | Workflow commit / job | Result | Fresh archive bytes / SHA-256 |
|---|---|---|---|
| Ubuntu R release 4.6.2 | cc19cd2a3afaaf5f9fb00a6d18b3a4c39c164ba5 / 160890065203 | 0E/0W/1N; PDF OK; missing HTML Tidy | 54,445 / `1531ce4d14fad90fbf691c9173d34cb47cc496ee485fec2df20d9630762f758b` |
| Ubuntu R devel 2026-12-25 r91158 | cc19cd2a3afaaf5f9fb00a6d18b3a4c39c164ba5 / 160890065917 | 0E/0W/1N; PDF OK; missing HTML Tidy | 54,444 / `2494746207bdaf8d1fd4f4d18b5f085d155a3839ac828e017043daad9a3292de` |
| macOS ARM64 R release | c06251911adaec42ee20b2db3395feaf4f73d1e3 / 160891076267 | 0E/0W/0N, PDF/HTML OK | 54,284 / `4e0253c51246ed514ea13fd642556d8ebb5d2ec45392bc19fd7bade2bb16fd0c` |
| Windows x64 UCRT R release | 65b7ac3c44e286e4b3091ccb180c3d7349aca897 / 160892827899 | 0E/0W/0N, PDF/HTML OK | 54,758 / `cade79a75a1920580e97aaf2315ce6d9741047ad53bab9dfcc055ec26bfa0870` |

Runs: [initial 52034948961](https://github.com/f-slg/fhirbuild/actions/runs/52034948961),
[macOS corrected setup 52035268833](https://github.com/f-slg/fhirbuild/actions/runs/52035268833),
[Windows final 52035804978](https://github.com/f-slg/fhirbuild/actions/runs/52035804978).
Final Mac and Windows PDFs both 104,350 bytes; SHA respectively
`156c8a89eb3cffd22ae7be3f63b1f481e21aad5df87c0f7c813de7e25ba7379b`
and `28d3c5190a167abfaff8ea11e11c2292df3d5f676b1abdfb35b47567f2f2abcc`.
Linux PDF checks passed but PDFs were not separately hashed because the
QA workflow required zero notes before its hash step. Earlier [Windows TeX
retry 52035225801](https://github.com/f-slg/fhirbuild/actions/runs/52035225801)
and [explicit mirror retry 52035441936](https://github.com/f-slg/fhirbuild/actions/runs/52035441936)
did not reach the final package check; last targeted script-file retry did.
No further runs or source fixes. No archives, manuals or licensed artifacts
uploaded. Original five-source freeze archive provenance remains at
[FINAL-FIVE-SOURCE-FREEZE](https://github.com/f-slg/fhircore/blob/qa/final-five-source-freeze-no-submission/docs/FINAL-FIVE-SOURCE-FREEZE.md).

## First release gates

- [x] Frozen exact ordinary source built with tar membership checked: no
  Rust lab, binaries, docs, workflow, tools or preflight notes.
- [x] DESCRIPTION reviewed: `Depends: R (>= 4.1.0)`;
  `Imports: fhirviews (>=0.5.1), jsonlite`;
  `Suggests: testthat (>=3.0.0), digest, xml2, fhircore (>=0.1.0)`.
  No Remotes. Stable optional adapter gate accepts exact 0.1.0 released
  interface, not arbitrary development SHA. Prior independent R4/R5 model
  tests and the five-source freeze are linked in original preflight.
- [x] Published minimum fhirviews 0.5.1 exercised, without modifying its
  repository, PRs or CI. The separate staged 0.6.0 pair is historical evidence,
  not a dependency requirement or publication claim.
- [x] Current full package checks with PDF manuals: Linux release/devel
  0E/0W/1 tooling NOTE each, macOS and Windows 0/0/0 and both manuals OK.
- [ ] Confirm actual published fhircore 0.1.0 on CRAN first; repeat install
  using only published regular CRAN dependencies (including Suggests);
  do not bypass dependency guards or set force-suggests false to conceal
  the unpublished dependency.
- [ ] Execute final CRAN incoming remote checks and current HTML Tidy
  readiness, review any new NOTE rather than suppress it. The current runs
  deliberately disable remote incoming checks.
- [ ] Verify owner-maintainer consent, public Authors@R and email details,
  exact original-code license/copyright notices, dependencies and written
  HL7 name permission (see [FHIR license terms](https://hl7.org/fhir/R5/license.html)
  and [CRAN policy](https://cran.r-project.org/web/packages/policies.html)).
- [ ] Reconcile final submission comments, archive membership, final source
  hash and release order with downstream fhiretl/fhirstack. Do not replace
  historical freeze archive hash with a fresh per-run build hash.
- [ ] Obtain explicit authorization for any upload, tag/release or submission.
  No CRAN, Winbuilder or external contact in this task. This is not blanket
  FHIR/clinical/production conformance or CRAN acceptance.
