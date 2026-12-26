# Explicit reviewed semantic subset, R4 ↔ R5 (experimental)

Not a general FHIR version translator. The output is a target-version
**wire-preserving semantic-copy preview**: only individually reviewed
same-meaning fields, with an unchanged JSON object but explicit distinct
source and target model manifests, version and scoped identity. If
anything requires migration, inference, rebasing, translation, or removal,
the resource is refused as a unit; there is no lossy fallback or partial output.

## Evidence and scope

The official HL7 cross-version IG 0.1.0
[Patient element map](https://hl7.org/fhir/uv/xver-r4.r5/0.1.0/ConceptMap-R4-Patient-element-map-to-R5.html)
and [Observation element map](https://hl7.org/fhir/uv/xver-r4.r5/0.1.0/ConceptMap-R4-Observation-element-map-to-R5.html)
describe the listed element relationships as equivalent. This is an
experimental mapping guide, not a normative full conversion guarantee.
The [R5 equivalent relationship](https://hl7.org/fhir/R5/codesystem-concept-map-relationship.html)
means definitions have equal meaning; our inverse is deliberately limited to
the exact same explicit value/datatype subset and only after both version
model gates pass. It is not an inferred inverse of every IG mapping.

| Individually allowed field | Basis and bounded meaning |
| --- | --- |
| Patient.id / Observation.id | [R4 Resource](https://hl7.org/fhir/R4/resource.html) and [R5 Resource](https://hl7.org/fhir/R5/resource.html) logical id; preserve exact synthetic id within explicit same namespace, distinct version-scoped keys, no patient matching or location rebasing |
| Patient.identifier / Observation.identifier | Both element maps; only system/value pair, [R4 datatype definitions](https://hl7.org/fhir/R4/datatypes-definitions.html) and [R5 datatype definitions](https://hl7.org/fhir/R5/datatypes-definitions.html), namespace and case/value retained, no identifier translation |
| Patient.active | Element equivalent; logical administrative record active flag, no inference of care or survival |
| Patient.name | Equivalent HumanName, restricted family/given/text, exact order retained; no name inference |
| Patient.gender | Equivalent administrative gender; [R4 codes](https://hl7.org/fhir/R4/codesystem-administrative-gender.html), [R5 codes](https://hl7.org/fhir/R5/codesystem-administrative-gender.html); same four values, no biological/clinical inference |
| Patient.birthDate | Equivalent date; full valid Gregorian date only, no date imputation |
| Observation.status | Equivalent status element, explicit shared code set from [R4 status](https://hl7.org/fhir/R4/codesystem-observation-status.html) and [R5 status](https://hl7.org/fhir/R5/codesystem-observation-status.html), no code recoding |
| Observation.code | Equivalent CodeableConcept meaning, only text representation; no terminology equivalence claim |
| Observation.subject | Equivalent element, but R5 target set changed; restrict to relative Patient/DEMO-* reference and same scope, [R4 Reference](https://hl7.org/fhir/R4/references-definitions.html), [R5 Reference](https://hl7.org/fhir/R5/references-definitions.html); never resolve or reinterpret |
| Observation.effectiveDateTime | Equivalent effective[x] element; only full date or UTC whole-second timestamp, exact lexical time retained, no offset conversion or imputation |
| Observation.valueString / valueBoolean / valueInteger / valueCodeableConcept | Equivalent value[x], exact shared explicit choices; text-only CodeableConcept, integer lexical and range gates |
| Observation.valueQuantity | Equivalent common value[x] choice, [R4 Quantity definitions](https://hl7.org/fhir/R4/datatypes-definitions.html) and [R5 Quantity definitions](https://hl7.org/fhir/R5/datatypes-definitions.html): preserve decimal precision, unit/system/code exactly if present (code requires system), no comparator or unit conversion |

The actual [R5 Observation change list](https://hl7.org/fhir/R5/observation.html)
adds Attachment and Reference(MolecularSequence) value choices and additional
subject targets, and adds triggeredBy. These are not inferred from shared
element names. All unsupported or unknown fields, metadata, extensions,
unreviewed datatypes, references and scope changes are blocked with loss
ledger path/reason; known removed/ambiguous model paths are flagged.
An emitted result has all supplied fields individually preserved, otherwise no
resource is emitted. The concept map is manually reviewed evidence, not
runtime-downloaded or automatically reversed. Exact pinned fhircore metadata
is used for matched path/cardinality/datatype membership and structural
validation of both source and target. A changed choice/reference target set
does not grant support for new alternatives.

## Example and evidence boundaries

```r
r4 <- build_core_model("/trusted/local/r4", "4.0.1")
r5 <- build_core_model("/trusted/local/r5", "5.0.0")
result <- build_semantic_r4_r5(
  '{"resourceType":"Patient","id":"DEMO-P","active":true,"gender":"unknown"}',
  r4, r5, "4.0.1", "5.0.0", source_scope="labA"
)
```

Only synthetic DEMO- ids and one UTF-8 JSON resource (raw bytes or character
scalar), <=1 MiB, no URL/file interpretation, recursive duplicate names/NUL
rejection. Exact input UTF-8 hash and output JSON bytes match the source
when accepted (not an R numeric serialization). Quantity accepts a plain
decimal lexeme of at most 40 digits; exponent/overflow/underflow forms are
outside scope and refused. The structural assembler still uses R numerics
internally for limited checking; output never substitutes those approximate
numbers. Decimal lexical preservation is not arbitrary-precision
arithmetic. Whole date or UTC timestamp is supported, others refused not
imputed. Default strict error contains diagnostic result with no output;
non-strict returns same refusal ledger with no resource. Any otherwise
eligible fields in a blocked resource are marked not emitted.

No clinical interpretation, terminology translation, source matching,
external/contained/versioned references, profile or FHIRPath validation,
production use, real data or live server. Tests download exact official
model archives before network isolation, verify hashes using fhircore's
central safe extractor, use installed release 0.1.0 provider, then run in
offline unprivileged namespace. No archives committed or artifacts uploaded.
No main, merge or CRAN submission.

## Explicit inherited Resource.id representation review

The initial diagnostic retry [51993302130](https://github.com/f-slg/fhirbuild/actions/runs/51993302130)
refused even valid positive fixtures at the precise matched Patient.id /
Observation.id datatype comparison. 38 probes actually ran, 14 correct
refusals and 24 failed assertions, no accepted conversion. The two existing
structural Patient assemblies accepted the same synthetic input, and the
other five reviewed Patient fields passed metadata checks. The two exact
models expose inherited Resource.id as FHIRPath System.String; the
FHIR-type extension differs between string and id. See the official
[R4 Patient snapshot](https://hl7.org/fhir/R4/patient.profile.xml.html)
and [R5 Patient snapshot](https://hl7.org/fhir/R5/patient.profile.json.html)
alongside the R4/R5 Resource logical-ID definitions. The same logical ID
meaning, 0..1 cardinality and common synthetic regex, exact same input
bytes, and both model gates make this an explicitly reviewed, narrow
representation exception, not a general type coercion. Only this exact
Resource.id string/id pair may pass. All other unlike-type comparisons
remain fail-closed. No acceptance claim until complete retest.
