# fhirbuild 0.1.0.9000

Accepts every resource type that the installed fhirviews can build.

References to contained resources (`#id`) are resolved inside their own
resource and appear as `contained` in the manifest. The levels of testing that
fhirviews 0.7 gives for each type are no longer taken as resource types.

Development baseline. Seven R4 resource types through the published
fhirviews construction engine; explicit source mappings; local
resource identity/reference checks; lossless JSON/NDJSON and
collection/transaction previews. No server writes.
