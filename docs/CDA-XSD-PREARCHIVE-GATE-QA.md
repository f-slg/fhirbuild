# Explicit CDA normative XSD gate before archive (QA-only)

Observed [CI 52024630846](https://github.com/f-slg/fhirbuild/actions/runs/52024630846), exact program `bec604dbfe660faacd9c56b1bf76a76401e04da7`, job 160856660060: green. Original `build_cda_archive()` stays an opaque archive, unchanged. All earlier evidence and six schema SHA-256 pins are in [the normative schema report](CDA-NORMATIVE-SCHEMA-ARCHIVE-QA.md).

The opt-in executable QA wrapper `cda_schema_archive_qa(document)` in `docs/qa-cda-schema-wrapper.R` is sourced only in the isolated QA workflow, not an installed/public API. It checks bounded literal UTF-8 raw bytes, denies DTD/declarations except exact fixture XML declaration, PI, XInclude and caller schema location hints. It checks six exact normative XSD hashes and fixed local paths before validating the input with local XSD, inside an OS no-route network namespace. Only for an XSD-positive instance does it call the existing installed R API. It returns the archive plus separate exact schema/input provenance. The schema closure is downloaded at exact public upstream commit; neither schemas nor external vocabulary are copied into the package/repo.

| Case | Observed |
|---|---|
| Basic + legal attestation fixtures, 2 | admitted, identical prior archive and digest; 964 and 1130 original bytes respectively |
| Empty recordTarget, empty structuredBody, invalid fixed class, missing author time, 4 | schema_invalid, redacted error and no archive output |
| DTD, PI, caller schemaLocation | redacted refusal |
| Tampered local CDA.xsd | schema_closed_pin; after exact-byte restore, success |

This is evidence for a *narrow synthetic structural gate*, not CDA clinical/semantic transformation, template-profile validation, terminology validation, signature validation, production approval or security sandbox. The fixed fixture directory and exact pins are not an open-file descriptor binding; same-user concurrent tampering is outside this QA contract. No real data, service, main/runtime changes, release or CRAN submission.
