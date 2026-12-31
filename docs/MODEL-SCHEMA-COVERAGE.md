# Coverage by layer: exact R4/R5 model discovery

`build_model_schema(version, model_archive)` reads the pinned local official package once and builds an in-memory metadata catalog (no network or persistence). `build_schema_fields(schema, resource)` queries concrete top-level definitions. Abstract types are listed separately but cannot be queried as concrete resources. Bundle, Binary and Parameters are special payloads, not ordinary row resources.

| Layer | R4 | R5 |
|---|---:|---:|
| Concrete resource names and top-level field metadata | 146 (143 row + 3 special) | 158 (155 row + 3 special) |
| Limited structural construction via build_versioned | Patient, Observation only | Patient, Observation only |
| Full nested type construction/terminology/profile validation | Not implemented | Not implemented |
| Semantic source conversion | Separate ADT/CDA experiments | Not implemented |

Unknown/abstract resources reject; schema queries are not proofs of conformance. Field rows expose exact direct paths from canonical base resource snapshots, cardinality and choice names, raw codes and FHIR-normalized types, profile and reference target metadata, contentReference, binding metadata and modifier flag. Repeating values are separated with vertical bars; bindings and profile/target metadata are descriptive only. Nested element structures and constraints are not traversed. A query result may be mutated by callers; it does not authorize construction. build_versioned independently verifies original archive on every call.

Expected exact resource names are the R4 and R5 subsets of fhircore's independent observed catalog, blob ae4e354c2373979c63d93ab7cbf35e09e4abc1af at https://github.com/f-slg/fhircore/blob/qa/institutional-contracts/inst/extdata/model-observed.csv . CI independently reads the same pinned official source archives and compares the names, abstract/category flags, and per-type field integrity for each concrete type. No model packages saved in Git, no artifact uploads. Other model releases remain unsupported by this API; fhircore tracks them separately.
