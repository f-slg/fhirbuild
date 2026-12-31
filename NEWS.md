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
