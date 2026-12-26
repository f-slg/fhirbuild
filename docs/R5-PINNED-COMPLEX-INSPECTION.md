# R5 pinned complex datatype structural inspection (experimental)

The [original R5 inspector](R5-ALL-RESOURCE-INSPECTION.md) exact baseline `59ef6104943fb2131cd0040f59126a605fdaa24b` with [CI 51987005237](https://github.com/f-slg/fhirbuild/actions/runs/51987005237) evaluated all 158 exact resource names, 158 unknown-field rejections, 127 required-root cardinality rejections, and 88 supported / 70 unsupported generated structural subsets. These are not clinically valid FHIR instances.

The new mode uses the verified shared core candidate `2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653` with [official R4/R5 datatype audit](https://github.com/f-slg/fhircore/actions/runs/51988918271). It uses `core_model_datatypes()` and `core_model_datatype_elements()` against the same pinned local model handle. For every encountered datatype it compares the exact base declaration and source fingerprint against the catalog and manifest. Resource and complex datatype fields use the same bounded walker for immediate min/max, choice and recursive schema paths.

```r
model <- build_core_model(Sys.getenv("FHIRBUILD_R5_PACKAGE"), "5.0.0",
  "2f0f2f057db5df6dc1033d7ec4aacde3f3bf5653")
probe <- build_r5_inspect(model,
  list(resourceType="Patient", id="DEMO-p",
       identifier=list(list(system="urn:demo:synthetic",value="DEMO-token")),
       name=list(list(family="Synthetic",given=list("Demo")))),
  datatypes=TRUE, preview=TRUE)
probe$status
probe$datatype_fingerprints
```

Default `datatypes=FALSE` retains the narrower original primitive/backbone scope. New mode opts in to these nine exact definitions only; no datatype schema reader is implemented in fhirbuild.

| Datatype | Structural subset and explicit boundary |
|---|---|
| Identifier, HumanName, Coding, CodeableConcept, Period, Address | Fields and cardinality from exact R5 snapshot; nested registered datatypes and explicitly supported primitive lexical values. No identifier equivalence, coding semantics, ValueSet validation, period ordering invariant or address validation. |
| Reference | Narrow synthetic relative `Type/DEMO-id` only. Checks exact declared target base profiles against concrete resource inventory; Resource wildcard allowed, unresolved abstract ancestry/custom profile unsupported. Optional type must agree exactly. No absolute, versioned, contained, logical/identifier-only references, or network lookup. |
| Quantity | **Metadata only:** unit/system/code/id. Numeric value and comparator unsupported. No measurement, precision, unit conversion or dosage semantics. |
| Attachment | **Metadata only:** safe title/contentType/language/creation/id only. Data, URL, hash, size and other content-bearing fields unsupported; no payload or network access. |

Unknown wire names reject. Extensions, implicitRules, contained resources, unknown/ambiguous schemas, unresolved content references, unregistered datatypes and profiled fields fail closed as unsupported. No partial preview on either status. Plain R objects only, bounded same as baseline, no original JSON number lexical preservation. No terminology, reference resolution, FHIRPath or clinical/profile conformance, regardless of supported_subset status. Never submit a preview to a live server on the basis of these checks.

The [original per-type observed probe fixture](../tests/testthat/fixtures/r5-inspector-baseline.csv) is a compact synthetic test report (not an HL7 model archive). New CI reruns baseline probe tests, then checks additional generated required structure and explicit positive/negative nested cases. Reports show distinct per-type probe statuses and datatype names, not patient information or payloads.

Official references: [R5 datatype definitions](https://hl7.org/fhir/R5/datatypes.html), [R5 References](https://hl7.org/fhir/R5/references.html), [R5 ElementDefinition](https://hl7.org/fhir/R5/elementdefinition.html). No specification/archive redistribution or clinical endorsement.
