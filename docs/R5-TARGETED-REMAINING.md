# Targeted remaining R5 structural types (experimental)

Baseline: [complex inspector exact green](https://github.com/f-slg/fhirbuild/actions/runs/51989380521), SHA [0fc2cde](https://github.com/f-slg/fhirbuild/tree/0fc2cde1ac5684524f3e7a32dd2243853cddefa7): **144/158 generated structural subsets**, 14 unsupported. No prior probe was a validated FHIR resource.

This branch uses the same exact shared core datatype pin `2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653` and pinned R5 model archive. The dedicated test reruns previous checks and the 158-type generated matrix, records the exact prior incompatible element path and declared type, and retries targeted structures with the additional explicit opt-ins.

```r
model <- build_core_model(Sys.getenv("FHIRBUILD_R5_PACKAGE"), "5.0.0",
  "2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653")

synthetic <- list(resourceType="PaymentNotice",id="DEMO-payment",status="active",
 created="2000-01-01T00:00:00Z",recipient=list(reference="Organization/DEMO-org"),
 amount=list(value=1L,currency="USD"))
build_r5_inspect(model,synthetic,datatypes=TRUE,advanced=TRUE,
                 integer_decimal=TRUE,preview=TRUE)
```

## Strict additional contracts

- **CodeableReference**: exactly one concept or relative synthetic reference. Both variants are unsupported because their equivalence is not checked. Reference variant requires exact allowed target kind from outer field-level targetProfile and any inner targetProfile; custom or unknown profiles and non-relative references remain unsupported. No identity matching, terminology, clinical equivalence or reference resolution.
- **TriggerDefinition**: only `named-event` with a synthetic DEMO-name. No timing, condition, data requirement, subscription or trigger evaluation/execution.
- **Money / Quantity**: only explicitly opted-in numeric value from a nonnegative **plain scalar R integer** (e.g. `1L`). R doubles even if whole, fractions, strings, NA, objects, vectors, comparator and negative integers are unsupported. This contract is intentionally narrower than FHIR decimal. It cannot establish original wire representation or preserve an arbitrary decimal lexeme. Money requires value and three uppercase currency letters; no currency terminology or payment validation. Quantity metadata-only preview remains available in earlier mode; no dosage, unit conversion or clinical claim. No production records, transactions or network access.
- Existing modes remain unchanged; additional modes must be explicitly selected. Other complex types, including Ratio, Timing and Dosage, remain unsupported unless separately implemented with exact metadata. Extensions, profiles, unresolved content references, unknown fields and invalid values fail closed. No partial preview.
- Neither before nor after does this tool evaluate FHIRPath invariants, full FHIR lexical grammars, terminology, clinical or profile conformance. Supported probes must not be treated as ready to submit to a server.

Prior [144/158 observed per-type fixture](../tests/testthat/fixtures/r5-complex-baseline.csv) is a synthetic CI evidence report, not a redistributed standard. New CI records prior and current blocker type/path and resulting counts for each exact type.

Authoritative references: [R5 datatype definitions](https://hl7.org/fhir/R5/datatypes.html), [R5 metadata datatypes](https://hl7.org/fhir/R5/metadatatypes.html), [R5 reference definitions](https://hl7.org/fhir/R5/references.html), [PaymentNotice](https://hl7.org/fhir/R5/paymentnotice.html), [EventDefinition](https://hl7.org/fhir/R5/eventdefinition.html).
