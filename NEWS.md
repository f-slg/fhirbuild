# fhirbuild 0.2.0 (proposed, unreleased)

- Integrate existing R4 tabular graph/preview operations, exact model inspection and limited synthetic structures.
- Add opt-in synthetic HL7 v2 ADT, V3 ITI-44 Add, CDA opaque archive and DSTU1 legacy Profile inspection adapters.
- Preserve explicit loss and validation boundaries; no production server submission or generic conversion.
- Keep the reference checks of 0.1.0.9000 (contained resources, Reference.type, HTTP
  authorities, Bundle identities) and resolve versioned relative references as
  `history_local` or `history_missing`.
- The manifest adds the columns `level`, `context` and `resolved_key`.
- Refuse Bundle previews when the version part of a reference is `.` or `..`.

# fhirbuild 0.1.0.9001 (compatibility candidate)

Discover supported constructor types at runtime; published 0.5.1 retains the seven-type legacy baseline. Add capability, mapping-field, binding-code and row-diagnostic APIs, host-scoped contained references, URI/reference distinction and manifest evidence levels. Dedicated CI pins fhirviews PR49 head 672ada20e29a878cd34ea05a5efcc4d6674c1f09 and asserts its 143/19/124 catalog; clinical profiles and performance claims are outside this change. The HL7 v2/R4/R6 native conversion architecture is planned in ADR-001, not implemented.

# fhirbuild 0.1.0.9000

The graph now resolves the `#` link from a contained resource to its host
as `container`. Duplicate contained ids within a host and nested contained
resources are rejected. URI fields for vaccine education, literature and
expressions no longer create spurious graph edges.
Check Reference.type against relative targets, contained resources and their
hosts. Refuse Bundle identities that URL dot-segment removal would change.

Check HTTP(S) authorities and ports before accepting external references or
building Bundle identities. Duplicate identity messages report a count and
keep the keys in the error object. The graph now reads the type catalog once
and builds the reference table in a single pass over the collected links.

Accepts every resource type that the installed fhirviews can build.

References to contained resources (`#id`) are resolved inside their own
resource and appear as `contained` in the manifest. The levels of testing that
fhirviews 0.7 gives for each type are no longer taken as resource types.

Development baseline. Seven R4 resource types through the published
fhirviews construction engine; explicit source mappings; local
resource identity/reference checks; lossless JSON/NDJSON and
collection/transaction previews. No server writes.
