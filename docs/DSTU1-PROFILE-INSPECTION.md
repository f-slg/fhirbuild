# DSTU1 0.0.82: actual original Profile, restricted payload inspection

Official [Patient release page](https://hl7.org/fhir/DSTU1/patient.html), [archived Profile display](https://hl7.org/fhir/DSTU1/patient.profile.json.html), [historical JSON serialization example](https://hl7.org/fhir/DSTU1/patient-example.json.html). The original machine-readable JSON was retrieved from https://hl7.org/fhir/DSTU1/patient.profile.json in isolated discovery CI run https://github.com/f-slg/fhirbuild/actions/runs/51975354947 : **60,688 bytes**, SHA-256 **acaf66886c5b60409ce4fed5c8f0e4d8613c66283cc290cf5983c3184c25a819**. No Profile file or licensed schema is redistributed in Git. Exact observed byte pin is not independent publisher cryptographic authentication. This legacy Profile has no internal version field; release association comes from exact official archived URL plus pinned bytes. Version 0.0.82 is not silently labelled as StructureDefinition or modern package.

The actual Profile uses structure[].element[].definition, not modern snapshot. Patient has no body id, gender is CodeableConcept, birthDate is dateTime, and active is boolean. The experimental inspector admits only primitive birthDate, active, deceasedBoolean/dateTime and multipleBirthBoolean/integer. Choice multiplicity is enforced from original definitions; unsupported known legacy complex fields (including gender) reject, as do unknown modern fields. Caller supplies synthetic external DEMO identifier and exact raw profile, no downloads in API.

```r
profile <- readBin("local/patient.profile.json","raw",n=4194305L)
payload <- charToRaw('{"resourceType":"Patient","birthDate":"2000-02-29","active":true}')
inspect_dstu1_patient(payload,profile,synthetic_id="DEMO-P")
```

This is a narrow historical payload inspector, not construction, general DSTU1 support, modern interoperability, validation, translation or clinical conformance. Remaining work: review historical schemas and Profile specifications for all resource/complex types, historical Atom/XML/JSON envelope handling, IDs/narrative/reference distinctions, verified independent historical validator and explicit version-to-version semantic mapping. No real data; no official examples copied.
