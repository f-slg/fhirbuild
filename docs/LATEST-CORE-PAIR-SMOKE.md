# Exact latest core + final views candidate pair smoke

[CI run 51995967515](https://github.com/f-slg/fhirbuild/actions/runs/51995967515), exact tested fhirbuild revision `5d9c4b6a7c03db4170782bd53c7e37a344498c77`, proposed core source `af19c2e66c9910ada47d05b273dc464cea5b518f` (0.1.0), final fhirviews `8c5f4805699398f66080965fe4de7cf87510d8de` (0.6.0.9000). **One bounded offline smoke job succeeded.** The preceding exact development-970 suite at `d7e7ce6d6f1c0703cf76d9da3cd4d7457a5c4c07` remains verified 7/7 and is not rerun here.

Only candidate provider allowlist/version semantics changed. Existing 970 and other development pin behavior remains, existing released 0.1.0 ordinary provider remains. The explicit new candidate SHA requires version 0.1.0 and existing release interface with datatype APIs. Normal `candidate_sha=NULL` continues to represent the ordinary release provider and cannot silently authorize experimental inspector behavior. Checkout SHAs are verified by CI; package version alone is not a Git attestation.

Actual paired synthetic smoke tested local exact R4/R5 model archive and manifest pins; 146/158 catalog counts; explicit af19 candidate mode and version; nested datatype Patient preview for both editions and unknown rejection; R5 inspector; R4/R5 semantic exact high-precision wire; R4 Parameters and graph; wrong/mismatched manifest, wrong SHA, old dev SHA with new version, and regular release-mode inspector refusal. All passed. This is not a new six-model matrix or a clinical/profile validation claim. No main/PR2/release changes, artifacts, CRAN submission or real data.

Exact call:
```r
model <- build_core_model(local_r4_directory,"4.0.1",
  candidate_sha="af19c2e66c9910ada47d05b273dc464cea5b518f",
  expected_manifest="sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245")
```
