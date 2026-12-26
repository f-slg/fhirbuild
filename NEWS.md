# fhirbuild 0.1.0.9001 (compatibility candidate)

Discover supported constructor types at runtime; published 0.5.1 retains the seven-type legacy baseline. Add capability, mapping-field, binding-code and row-diagnostic APIs, host-scoped contained references, URI/reference distinction and manifest evidence levels. Dedicated CI pins fhirviews PR49 head 672ada20e29a878cd34ea05a5efcc4d6674c1f09 and asserts its 143/19/124 catalog; clinical profiles and performance claims are outside this change. The HL7 v2/R4/R6 native conversion architecture is planned in ADR-001, not implemented.

# fhirbuild 0.1.0.9000

Development baseline. Seven R4 resource types through the published
fhirviews construction engine; explicit source mappings; local
resource identity/reference checks; lossless JSON/NDJSON and
collection/transaction previews. No server writes.
