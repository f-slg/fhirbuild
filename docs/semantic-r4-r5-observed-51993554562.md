# Observed reviewed R4↔R5 synthetic semantic subset

[CI 51993554562](https://github.com/f-slg/fhirbuild/actions/runs/51993554562)
passed on exact tested SHA `c5823ae33143ff76c093567dff1c926b232368bb` (job 160757142131).
All 38 named cases passed: eight accepted positive round-trip fixtures
(16 direction evaluations), 30 intentional refusals. Exact shared core
0.1.0 checkout a93e04227ff6086804ff158f37e9ba713858b098, stable fhirviews
0.5.1, fhirbuild candidate 0.2.0. Exact official archives checked before
isolating the unprivileged R process, with distinct network namespace,
loopback only, empty IPv4/IPv6 routes. Shared model manifests:

- R4 4.0.1 `sha256:610c62e18e2a4b1fc332da171113c4a1556c9a64e3320711bc09bfb1e91a8245`.
- R5 5.0.0 `sha256:f5f9b92e2c9556f82891795bf0d18b870019a4e296ea8b3d456efd440f95b2e1`.

Initial [51992983932](https://github.com/f-slg/fhirbuild/actions/runs/51992983932)
stopped at first accepted-fixture assertion. Diagnostic retry
[51993302130](https://github.com/f-slg/fhirbuild/actions/runs/51993302130)
ran all 38: 14 PASS and 24 FAIL, no positive output, due to the inherited
Resource.id compiler representation discrepancy (R4 normalized string vs
R5 id). Both existing Patient structural validators accepted the synthetic
input, other reviewed Patient fields matched. Final narrow fix reviewed
only this exact matched Resource.id representation pair, with common
strict synthetic logical id regex and same source scope retained; tested
explicit ledger reason on both directions and no broad datatype exception.
This closes that diagnosed blocker; the original rejection evidence is
not rewritten.

## Positive round-trip evidence

Patient identifiers and Unicode name, active flag, administrative gender,
leap-day DOB; Observation exact quantity lexical value
9007199254740993.01 and 12.50, unchanged relative Patient reference and
UTC timestamp, shared valueString/Boolean/Integer/text CodeableConcept,
date-only effectiveDateTime. Each positive input carries an unchanged
UTF-8 output wire and fingerprint in both directions, all ledger fields
marked preserved, source and target version-scoped identity keys remain
distinct, reference resolution not performed. No R numeric serialization,
unit/coding translation or patient matching.

All 30 negatives have exact expected reason, accepted false,
resource_json NULL, no ledger preserved claim. This includes version/model
mismatch, scope change, invalid synthetic IDs, unsupported gender and date
lexemes/timezone offsets, new R5 target and value choices, removed
triggeredBy, unknown fields, history/modifierExtension, unsupported
quantity members, exponent overflow/underflow, precision bound, invalid
integer lexical/range, choice collision, missing required code,
recursive duplicate member and raw NUL, URL/file or R-list input,
and strict default error/no output. See CSV for exact case labels.
No clinical interpretation, profiles, general FHIR validation, all-resource
conversion or production deployment. No source archive redistribution,
uploaded artifacts, main/merge/release or CRAN submission.

This is an experimental branch. The dedicated model test script explicitly
requires exact model directories and verified isolation; normal CRAN
package checks must not try to download or run this model harness without
those prerequisites. If promoted, move/gate it for opt-in CI and perform
the separate full CRAN readiness procedure.
