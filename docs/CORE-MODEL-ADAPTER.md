# Shared fhircore candidate model adapter (opt-in)

Pinned candidate [f6ba4d1fa2f8c6d10eb9d6bae46d33879b669fb8](https://github.com/f-slg/fhircore/tree/f6ba4d1fa2f8c6d10eb9d6bae46d33879b669fb8), version 0.0.0.9000. Existing standalone R4/R5 experimental construction and stable fhirviews dependency remain unchanged. This candidate path delegates model reading to core_model_open/core_model_elements; reads the central candidate's observed manifest pin table and does not duplicate parser, schema selection or catalog.

```r
model <- build_core_model("local/extracted/package", "5.0.0",
  candidate_sha = "f6ba4d1fa2f8c6d10eb9d6bae46d33879b669fb8")
build_core_catalog(model)
build_core_elements(model, "Observation")
```

Use a verified exact source checkout of fhircore. Runtime candidate SHA argument is explicit opt-in/installation attestation, not cryptographic proof of an installed binary; RemoteSha is checked when recorded. CI explicitly fetches exact commit, verifies HEAD, installs it, and extracts selected safe model files using the candidate's own helper. Manifest fingerprint verifies extracted source bytes; no download in R adapter. No production/institutional authorization or trust established.

Coverage: DSTU1 observed legacy listing only; official model metadata DSTU2 (1.0.2), STU3 (3.0.2), R4 (4.0.1), R4B (4.3.0), R5 (5.0.0), R6 ballot snapshot (6.0.0-snapshot1). Actual construction remains limited R4/R5 Patient/Observation on prior separate path. Clinical profiles/terminology/invariants/transformation and future unpinned releases not supported. R4/R5 parity tests compare all top-level fields against the prior independently verified metadata reader; other releases are shared core-only introspection. No parser copy or model archive storage in Git.
