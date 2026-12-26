# Isolated fhirbuild integrated development candidate 0.3.0.9000

This branch is NOT main, PR2, prepared CRAN 0.2.0 release, or a release. Its source foundation is independently tested consolidated R4 release preflight `5daf912fe55df48e7f20b7c8cda103540d83495c`. The following exact experimental code blobs are integrated without replacing prior narrower APIs:

| Component | Independent source revision | Scope |
| --- | --- | --- |
| R4 table/graph, versioned reference identity, collection/transaction preview, CDA archive, V3, DSTU1, exact local release-model provider, Parameters | 5daf912fe55df48e7f20b7c8cda103540d83495c | Bounded synthetic build/inspection; no network persistence or validated clinical claims |
| Six-model structural inspector / historical residual checks | 5afc9fe37f19aa8c26f05653b0e4e649493bc90c | Exact structural subset preview using local model files; 776 resource-version pairs in independent CI |
| R4–R5 reviewed semantic subset | c5823ae33143ff76c093567dff1c926b232368bb | Patient/Observation explicitly reviewed equivalent fields, same scope, exact original JSON wire, reject unreviewed or unsupported fields with loss ledger |
| Bounded native framed ADT batch | e4d522acb0b7baf71c4e0b84b2c2ea59cf775452 | Existing synthetic R4 ADT limited mapping, one opt-in native process per batch, input/output caps and source-binding; duplicate identities rejected, never merged |

Merged only necessary runtime sources, public exports, documentation and tests. The R/core-adapter preserves original exact installed release 0.1.0 behavior and original candidate allowlist, adding the two already verified development model API pins. All external model tests require explicitly prepared local official archives and fingerprints. User-supplied source data is not used; no live servers. Rust source is separate from the R package tarball; the runner is never built or fetched by package install/check. Semantic regression script resides in CI-only tools, not automatically executed by R CMD check. The dedicated batch test default preserves 100+1000 original workloads; integrated smoke uses its explicit 100-record mode and runs all hostile/identity tests. No 100k benchmark repeated.

Integration tests use exact core `970ca940f6e3b1ba58de8722de98bbb8967b83da` (experimental 0.0.0.9000), strict exact fhirviews `48e607453a0512864ef0a8245976af014c448962` (unpublished 0.6.0.9000). This does NOT repin the separately proven stable release path or imply published dependency availability. Exact candidate runtime identity and results are in CI, not inferred from independent branches.

## Public experimental usage (synthetic)

```r
# Directory holds authorized pinned extracted official base model files.
core_sha <- "970ca940f6e3b1ba58de8722de98bbb8967b83da"
m4 <- fhirbuild::build_core_model(local_r4_directory, "4.0.1", core_sha)
m5 <- fhirbuild::build_core_model(local_r5_directory, "5.0.0", core_sha)
patient <- list(resourceType="Patient", id="DEMO-P", active=TRUE)
fhirbuild::build_release_inspect(m4, patient, preview=TRUE)
fhirbuild::build_semantic_r4_r5('{"resourceType":"Patient","id":"DEMO-P","active":true}',
                               m4,m5,"4.0.1","5.0.0","lab-demo")
fhirbuild::build_parameters(m4, list(list(name="demo",valueString="Synthetic")))
# Native runner must be separately compiled, trusted and pinned.
# build_hl7v2_batch(messages, runner_path, runner_sha256)
```

Do not confuse base structural fixture acceptance with complete R4/R5 profile conformance, conversion coverage or clinical identity equivalence. The 143 R4 row mappings use exact candidate engine; Bundle/Binary/Parameters follow special scoped APIs. 776 exact base resource/version pairs cover six modern editions only; DSTU1 has a separate limited legacy inspection, R6 remains exact experimental snapshot. No general HL7 V2/V3/CDA or FHIR semantic conversion; no clinical, regulatory or deployment claim. Released-source preflight and CRAN submission are separate.

## Actual coherent integration evidence

[CI 51995331443](https://github.com/f-slg/fhirbuild/actions/runs/51995331443), exact tested revision `d7e7ce6d6f1c0703cf76d9da3cd4d7457a5c4c07`: **7/7 jobs succeeded**. All six model lanes pin official archives and replay exact inspector tests offline including historical and R5 targeted cases. Actual [776 unique resource/version rows](evidence/integrated-development-structural-probes.csv) all accepted the generated bounded structural subset; all 776 deliberately unknown elements rejected. No full clinical conformance claim.

Integrated job passed 38 reviewed semantic tests including precision-preserving exact input JSON copy and explicit negative/loss cases. Locked native component tested (5 tokenizer tests, original ADT CLI and batch hostile-frame checks); 100-record R parity smoke accepted 75 and rejected 25 with exact replay and individual entry-point equality, single run batch 0.609s vs singles 2.416s. Dedicated earlier batch evidence remains distinct; no large repeated benchmark. R4 graph/identity/history, special Parameters, CDA archive and V3 synthetic boundary tests also passed. Ordinary R source package build/check without optional external models/runner reached **Status: OK**. These are exact candidate integration gates, not CRAN --as-cran or release availability. No main/PR2/release changes.
