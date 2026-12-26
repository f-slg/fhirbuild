# Integrated development cross-platform QA

Exact tested workflow-only revision `da1190ee8690038f836d80f78eed1819d0b83fe1`, runtime unchanged from `5d9c4b6a7c03db4170782bd53c7e37a344498c77`. [CI run 51999014869](https://github.com/f-slg/fhirbuild/actions/runs/51999014869): **5/5 jobs succeeded**. Installed exact core `af19c2e66c9910ada47d05b273dc464cea5b518f` and views `8c5f4805699398f66080965fe4de7cf87510d8de` for R package checks.

| Package source check (no external fixture or native runner) | R | Architecture | Errors / warnings / notes |
| --- | --- | --- | --- |
| Linux | 4.1.3 minimum supported series | x86_64 | 0 / 0 / 1 |
| Windows UCRT | 4.6.2 | x86_64 | 0 / 0 / 1 |
| macOS hosted arm64 | 4.6.2 | aarch64 | 0 / 0 / 1 |

All three executed R CMD check --as-cran --no-manual. The single observed NOTE on each is CRAN incoming feasibility: development version `0.3.0.9000` contains a large version component. This is intentional for an isolated development branch, not a release candidate version or proof of CRAN acceptance. Remote incoming checks disabled; model and runner-dependent fixtures are intentionally absent. No platform code fixes needed.

Separate native checks:

| Native target | Rust locked compilation + tokenizer + original CLI and malformed batch guards | CLI 100-message parity | R bridge |
| --- | --- | --- | --- |
| Windows x86_64-pc-windows-msvc | PASS | 75 accepted / 25 rejected; exact per-message and batch replay | Not supported: existing R external-runner adapter is Unix-only |
| macOS aarch64-apple-darwin | PASS | 75 accepted / 25 rejected; exact per-message and batch replay | PASS: Unix R single/batch 100 parity and hostile frame, source binding, identity negatives, using baseline published imports for native-only smoke |

macOS single observed R comparison: batch 0.670s, one-by-one 4.558s, same synthetic workload (not performance promise). Prior Linux native R integration evidence remains at [run 51995331443](https://github.com/f-slg/fhirbuild/actions/runs/51995331443). No native build is required by R source package checks; binaries not uploaded. No Linux arm64, macOS Intel, Windows R adapter, production data, FHIR server, clinical validator, main changes, submission, release, or artifacts.
