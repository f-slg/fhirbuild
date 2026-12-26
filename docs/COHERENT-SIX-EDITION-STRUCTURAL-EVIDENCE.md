# Coherent six-edition exact structural regression

Exact runtime + QA revision `5afc9fe37f19aa8c26f05653b0e4e649493bc90c`, pinned shared model provider `970ca940f6e3b1ba58de8722de98bbb8967b83da`, published fhirviews 0.5.1. [GitHub Actions run 51993381163](https://github.com/f-slg/fhirbuild/actions/runs/51993381163), latest attempt **6/6 jobs succeeded**. Original R4 job failed solely before model retrieval due DNS resolution of packages2.fhir.org; one failed-job retry with no code changes succeeded. All six editions verified exact archive SHA-256 and manifest, then replayed bounded synthetic tests with networking disabled. The runtime code is the same as the earlier verified historical residual fix; the only changes were QA assertions and six-edition workflow.

| Edition | Concrete resource/version pairs | Bounded generated subsets accepted | Deliberately unknown element rejected |
| --- | ---: | ---: | ---: |
| DSTU2 1.0.2 | 94 | 94 | 94 |
| STU3 3.0.2 | 117 | 117 | 117 |
| R4 4.0.1 | 146 | 146 | 146 |
| R4B 4.3.0 | 141 | 141 | 141 |
| R5 5.0.0 | 158 | 158 | 158 |
| R6 6.0.0-snapshot1 (experimental) | 120 | 120 | 120 |
| **Total unique resource/version pairs** | **776** | **776** | **776** |

The [observed 776-row CSV](evidence/coherent-six-edition-structural-probes.csv) was extracted from actual latest-attempt logs, exact uniqueness by release/resource, not a generated declaration matrix. ID-only tests are separately recorded and are not domain coverage. All generated subset checks returned the supplied resource unchanged after structural gates; all unknown-element negative probes produced no resource. Additional targeted legacy and R5 negatives remained enabled; release-specific tests intentionally skip on inapplicable editions.

This demonstrates **bounded local structural subset** support, not every legal element/choice combination, FHIRPath invariant engine, arbitrary profile or terminology conformance, complete cross-version conversion, reference resolution, clinical or institutional validation, JSON decimal lexical precision, server support, or actual publication. R6 remains a pinned ballot snapshot, not stable. DSTU1 legacy inventory/inspection is separate. No real PHI, network calls from inspector, main merge, tag, release, CRAN submission or workflow artifacts.
