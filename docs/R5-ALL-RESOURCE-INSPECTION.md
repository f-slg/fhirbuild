# Exact R5 all-resource structural inspection (experimental)

The R5 inventory contains **158 concrete resource types**, including special payload resources. This branch generalizes field inspection across those exact types using the already-pinned local shared fhircore metadata reader. **Inspection coverage is not full construction coverage, and neither is FHIR conformance**.

```r
library(fhirbuild)
# Set FHIRBUILD_R5_PACKAGE to the approved, locally extracted package directory.
# The caller must independently verify publisher provenance, the source archive
# hash and exact fhircore checkout; the adapter checks the observed manifest.
model <- build_core_model(Sys.getenv("FHIRBUILD_R5_PACKAGE"), "5.0.0",
  "05c2a73b8d82678a2fbaabf9ca66baee63d4e351")
result <- build_r5_inspect(model,
  list(resourceType="OperationOutcome", id="DEMO-outcome",
       issue=list(list(severity="information", code="informational"))))
result$status
result$conformance
result$resource # NULL by default
# Only if deliberately requesting an unchanged synthetic structural preview:
p <- build_r5_inspect(model,
  list(resourceType="Parameters", id="DEMO-p",
       parameter=list(list(name="demo",valueString="synthetic"))), preview=TRUE)
```

## Exact boundary

- Inspect exact concrete resource name (abstract types and case aliases rejected).
- Match the direct fields and concrete JSON-choice names of the shared snapshot; check minimum and maximum immediate cardinalities, recurse into unambiguous BackboneElement paths, and check a narrow explicit primitive lexical subset.
- Complex datatypes (including Reference and CodeableConcept), precision-sensitive decimal and integer64, unresolved content references, primitive extension siblings, Extension/modifierExtension, contained values and implicitRules, profiled types and ambiguous schema paths return **unsupported**. Ordinary unknown fields, malformed primitive values and missing required supplied structure are **rejected**. No partial resource is emitted on either status.
- `supported_subset` explicitly does NOT establish FHIRPath invariants, terminology, semantic constraints, profile conformance, Reference resolution, complete lexical grammars, or wire precision. Core exposes base structural metadata, not an invariant engine or datatype schemas. A caller can request an unchanged list as a structural preview; clinical validation and publication are not performed.
- Bounded plain R lists only; no arbitrary JSON parsing, model downloads in package execution, patient data, or server access.

## Evidence and next steps

The dedicated workflow obtains and verifies only the pinned official R5 model archive in CI, exercises all 158 type names with mandatory-field, generated-required-structure and unknown-field probes, exercises required complex datatypes where present, and separately tests complete synthetic structural fixtures and intentionally malformed cases. Its report distinguishes ID-only structural probes from fuller synthetic fixtures; ID-only acceptance never proves resource validity.

Next: extend the shared core datatype-schema API and populate an explicit profile/invariant evaluation registry. Keep unavailable types and content reuse fail-closed; add authorized synthetic representative positive and negative cases per resource as supported datatypes expand. Exact R4/R4B/R6 and historic versions need separate verified semantics, not R5 mappings by analogy.

Authoritative resources: [R5 resource index](https://hl7.org/fhir/R5/resourcelist.html), [R5 JSON format](https://hl7.org/fhir/R5/json.html), [R5 data types](https://hl7.org/fhir/R5/datatypes.html), [R5 ElementDefinition](https://hl7.org/fhir/R5/elementdefinition.html), [R5 license](https://hl7.org/fhir/R5/license.html). This experimental code does not redistribute the specifications, archives or examples. HL7 and FHIR are registered trademarks; no endorsement or clinical conformance is claimed.
