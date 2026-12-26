# Normative CDA R2 schema / opaque archive independent QA

**Observed:** [CI 52024359333](https://github.com/f-slg/fhirbuild/actions/runs/52024359333), job 160855778381, green; exact QA commit `d4d3f3b8f732a363c5d9ecc7f2a5b596ea33579a`; unchanged experimental archive runtime `7951cfaf3add113490610ce494fa10167c8cbbaa`. Linux installed R API, no routes during validation, official local base schema.

## Provenance

HL7's [CDA-core-2.0 repository](https://github.com/HL7/CDA-core-2.0/tree/e922fc35586fd2629f0c8a021080bca9ab424e18/schema/normative) identifies this directory as the originally published **base normative** CDA R2 schema, not SDTC extensions or C-CDA templates. Six schema files only, fetched at exact commit and verified against their Git blob SHA before schema load. SHA-256 observed:

| File | SHA-256 |
|---|---|
| CDA.xsd | eedb18548c905534233252144dbc86d5aa64e22ff77aa8d25cc78e8d2a31afac |
| POCD_MT000040.xsd | 88e057edafa22ab7205c303e3cf1c09a5c899481601447e74dbc6d312b32599b |
| NarrativeBlock.xsd | 8f02813bd43e0e1f383543dc22da1880ab8d93868116ee511888241cb8ebdfac |
| datatypes-base.xsd | 0c7dd69c07d41e18b02ece1aaf8a7a49d7f41bf1c2fa2b09e0932dd9446a3826 |
| datatypes.xsd | e3ced45f77a48478e7db3b50cb753b50eb0f39fd2c3228e2faebde1945f6045f |
| voc.xsd | 22970695278df249ead5aacced0cdf9a77b731bd249d7f2234dd3f79511e4b6b |

The schema's inherent base datatype/enumeration dependencies were used exclusively; no terminology service, separate licensed vocabulary, actual patient document or schema redistribution. XSD pass does not establish clinical meaning, template-profile conformance, terminology or legal validity.

## Results

| Synthetic case | XSD errors | Original opaque archive API |
|---|---:|---|
| Basic document | 0 | archived; exact 964 bytes |
| Legal attestation markup | 0 | archived; exact 1130 bytes |
| Empty recordTarget | 1 | archived without schema validation |
| Empty structuredBody | 1 | archived without schema validation |
| Invalid fixed classCode | 1 | archived without schema validation |
| Missing author time | 1 | archived without schema validation |

Positive SHA256: basic `7e670d4da921159827319c26cea83194c861a2aa916510fad1cfc5a6092716fa`; attestation `5dcd9952b47c84036ec3ec2188b761e59182f1b6af0e0a7bda52895b36d4e45a`. Both replay deterministically; exact original CRLF and XML bytes recovered from Binary, DocumentReference id and Binary id equal full source digest, exact synthetic document identifier, size and SHA1 Attachment hash checked, local reference binds Binary. No inferred subject, author, type or clinical context. Legal attestation is a presence flag only, signature_verified and transferred remain false.

Five unrelated API safety controls refused redacted: DTD, processing instruction, wrong namespace, non-DEMO id, wrong target release.

## Interpretation and next gate

The experimental archive operation is **not a CDA semantic transformation or conformant document intake**. The four malformed-but-well-formed schema negatives demonstrate the distinction. If a future opt-in conformant route is wanted, require an explicit offline exact-pinned schema gate before archive, with independently recorded validation result and no silent schema-invalid acceptance. Keep opaque archiving explicitly separate. Additional profile/Schematron, vocabulary and signature validation are not implemented by this QA. No server or production writes, no release/CRAN or runtime change.
