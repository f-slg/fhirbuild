# Experimental V3 patient add: local, synthetic, test-only

**Scope:** one bare XML interaction, HL7 V3 2008 Normative Edition `PRPA_IN201301UV02` (Patient Registry Record Added), as profiled by IHE ITI-44. No SOAP, acknowledgments, registry operations, patient identity matching, revision/merge, live transport or other V3 interactions. This is a hand-written local grammar for a tiny subset, not an XSD or IHE conformance implementation. The exact sample was independently constructed with fictional data.

Primary references:
- [IHE ITI-44 §3.44.4.1](https://profiles.ihe.net/ITI/TF/Volume2/ITI-44.html): patient-add interaction, model and wrapper restrictions.
- [IHE Appendix O](https://profiles.ihe.net/ITI/TF/Volume2/ch-O.html): transmission/control act wrapper structure.
- [IHE Appendix E](https://profiles.ihe.net/ITI/TF/Volume2/ch-E.html) and [Appendix Z](https://profiles.ihe.net/ITI/TF/Volume2/ch-Z.html): identifier domain and URI conventions.
- [FHIR R4 Patient](https://hl7.org/fhir/R4/patient.html), [RIM mappings](https://hl7.org/fhir/R4/patient-mappings.html), [V3 administrative gender](https://hl7.org/fhir/R4/v3/AdministrativeGender/vs.html): target semantics; the adapter only translates M/F.

The function accepts only local raw UTF-8 XML bytes, capped at 256 KiB, one exact interaction/namespace and one narrowly restricted synthetic payload. It rejects DTD, markup declarations, all PIs except a genuine XML declaration, alternate encodings, foreign elements/attributes, extra fields or nodes, unsupported codes, null-flavored patient IDs, repeat identities, extra name parts, and non-day birth precision. It validates fixed test processing and fictional 2.999 identifier roots, DEMO-MSG/DEMO-PAT tokens, DemoFamily*/DemoGiven* names, fixed demonstration provider and custodian, and exact attributes/order. These fences do not make arbitrary real data anonymous.

| Source within the patient role | R4 Patient output |
|---|---|
| `id/root` and `id/extension` attributes | `identifier.system` with urn:oid prefix and `identifier.value` |
| `patientPerson/name/family`, `given` | one `name` with single family and given |
| `administrativeGenderCode` M or F with explicit V3 code system | `gender` male/female |
| `birthTime` full valid day | `birthDate` ISO full date |

No logical FHIR id, active flag, organization reference or FHIR Provenance object is asserted. The return is a local list: resource plus source exact bytes in Base64, SHA-256 and a loss ledger; wrapper, role/registration status, provider/custodian and transmission/acknowledgment actions are not semantically translated. The returned provenance is a local envelope, not a FHIR Provenance resource or signature validation. No clinical conformance, lossless semantic conversion or real publishing capability is claimed. Protect raw source data; do not use real patient records.

`build_v3_patient_add(document, target = "4.0.1")` is experimental. The hand-authored fixture in tests demonstrates the accepted grammar, not normative validation or a sample from the HL7/IHE specification. Licensing-dependent specifications/schemas have not been copied or bundled. Before expanding coverage, obtain appropriate authorization for official XSD and clinical/terminology validation, add audited mapping rules and require independent verification. 
