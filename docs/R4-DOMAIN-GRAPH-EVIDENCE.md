# Actual R4 domain graph coverage

Executed [CI run 51985124497](https://github.com/f-slg/fhirbuild/actions/runs/51985124497), exact test commit `69b219edd550fc701ae69f14a1665c571d9f52fe`, integrated runtime `aaf806d2fed32e33661aeb9c75aa7b5ccb1df7a3`. fhirviews engine `672ada20e29a878cd34ea05a5efcc4d6674c1f09`; upstream QA data/script exact `852da6109691a8675ff011e00dcfef13ccafbfea`; fhircore `05c2a73b8d82678a2fbaabf9ca66baee63d4e351`.

The gate executes the existing QA before reusing its exact source maps, original normalized local examples and bounded synthetic gap cases. No examples are redistributed or downloaded from external data sources. The test maps all 147 fixtures through public build_mapping, build_source, build_graph (explicit allow_external), build_resources and build_bundle_json. Accepted output matches upstream NDJSON exactly and parsed bundle resource semantically. This is not a clinical/profile/terminology/server validator nor an assertion that every possible element is supported.

| Actual measured gate | Result |
| --- | ---: |
| Normalized fixture examples + synthetic gap examples | 139 + 8 |
| Full fixtures accepted | 145 / 147 |
| Concrete R4 row types with full positive graph | 141 / 143 |
| Types with at least one positive closed graph | 53 / 143 |
| No accepted full fixture: rejected by graph reference policy | ServiceRequest, Task |
| Separate Bundle collection preview | pass |
| Separate Binary CDA archive byte equality | pass |
| Parameters row constructor | explicitly rejected, not implemented |

Both rejected fixtures have an unsupported literal reference at `contained[0].target[0].reference`. The graph rejects unsupported reference forms even under allow_external; no relaxation was introduced to improve the success count. Missing or external references on otherwise accepted instances remain explicitly recorded. The result does not demonstrate resolving those references or clinical validity.

Observed per-type [CSV](evidence/r4-domain-graph-types.csv) and per-fixture [CSV](evidence/r4-domain-graph-fixtures.csv) contain only names, counts, outcome classes and reference field paths, not raw fixture values or resources. These differ from the prior ID-only 776-pair audit. No production data, no live server, no workflow artifacts, no main merge/release.
