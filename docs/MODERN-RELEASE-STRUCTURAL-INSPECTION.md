# Exact modern release structural inspector (experimental)

New opt-in `build_release_inspect()` uses the exact shared fhircore pin `970ca940f6e3b1ba58de8722de98bbb8967b83da`, [official six-release datatype audit 51990499620](https://github.com/f-slg/fhircore/actions/runs/51990499620). It reuses the shared local resource/datatype metadata loader and generalized structural walker; the previous R5-specific entry point and exact tested [158/158 R5 synthetic subset evidence](https://github.com/f-slg/fhirbuild/actions/runs/51989990465) are preserved.

| Exact version | Concrete inventory |
|---|---:|
| DSTU2 1.0.2 | 94 |
| STU3 3.0.2 | 117 |
| R4 4.0.1 | 146 |
| R4B 4.3.0 | 141 |
| R5 5.0.0 | 158 |
| R6 6.0.0-snapshot1 (experimental) | 120 |

The inventory counts are not construction coverage. Each release's CI independently records exact resource names, root-required cardinality, unknown-field probes and generated mandatory structure, with failure path/code and datatype if unsupported.

```r
model <- build_core_model(Sys.getenv("FHIRBUILD_LOCAL_PACKAGE"),"4.3.0",
  "970ca940f6e3b1ba58de8722de98bbb8967b83da")
probe <- build_release_inspect(model,
 list(resourceType="Patient",id="DEMO-p",active=TRUE,
      name=list(list(family="Synthetic",given=list("Demo")))),
 datatypes=TRUE,preview=TRUE)
probe$status
probe$release_stability
```

## Exact release differences and limitations

- DSTU2 uses historical Resource type definitions and explicitly catalogued base datatype names. HumanName.family is repeating in that release, rather than the singleton used subsequently. DSTU2 Reference target constraints use `type.profile`; only explicit singleton base profiles per alternative are admitted. The conjunction of multiple profiles in one entry, custom profiles, unresolved historical type aliases, nameReference and contentReference are unsupported. STU3 and later use targetProfile; no implicit conversion or guessed ancestry.
- STU3 TriggerDefinition's synthetic named-event field is `eventName`; subsequent supported editions use `name`. No trigger timing/condition/data evaluation. Money uses the separate explicit nonnegative R integer value/currency lexical subset only in R4/R4B/R5/R6; no arbitrary decimal, no inferred historical Money conversion. Quantity numeric value requires the same explicit exact R integer contract. CodeableReference is registered only for R4B/R5/R6 and uses one concept or exact scoped synthetic relative reference, never both equivalence.
- All complex types are opt-in. Exact local datatype metadata must be present in the verified catalog; missing, abstract, constrained, ambiguous declarations are unsupported. Fields and choices are checked against that exact edition, not against R5 by analogy. Primitive lexical subsets are deliberately narrower than full standard and retain no original wire precision claim.
- Unknown fields, extensions, implicitRules/contained, unsupported precision, invalid types, unresolved references and constrained profiles fail closed. No partial preview. No real patient data, model download from package code or live server access. No terminology/invariant/profile/semantic validation, clinical equality or full conformance. R6 explicitly marks experimental exact snapshot; DSTU1 remains historical only.

Authoritative release-specific sources: [DSTU2 ElementDefinition](https://hl7.org/fhir/DSTU2/elementdefinition-definitions.html), [DSTU2 datatypes](https://hl7.org/fhir/DSTU2/datatypes.html), [STU3 ElementDefinition](https://hl7.org/fhir/STU3/elementdefinition-definitions.html), [STU3 metadata datatypes](https://hl7.org/fhir/STU3/metadatatypes.html), [R4](https://hl7.org/fhir/R4/), [R4B datatypes](https://hl7.org/fhir/R4B/datatypes.html), [R5](https://hl7.org/fhir/R5/), [R6 exact snapshot](https://hl7.org/fhir/6.0.0-snapshot1/).
