# CDA R2 opaque archive experiment

This R package API does not convert clinical semantics. It recognizes a narrow synthetic CDA R2 ClinicalDocument header and archives the exact bytes as R4 Binary plus DocumentReference. The envelope includes SHA-256, byte count, original identifier, explicit unconverted semantic ledger, and signature/attestation flags. The DocumentReference status is current for this new archive reference only; it does not assert original CDA clinical/legal status. Attachment.hash is SHA-1 base64 as defined for R4; SHA-256 is independently recorded in the envelope. All IDs are 64-character SHA-256 hex, fullUrl uses example.invalid, and relative Binary reference is explicit. No signature verification, transfer, or newly signed Composition/document Bundle.

```r
library(fhirbuild)
# Only a controlled synthetic fixture; file bytes remain unchanged.
bytes <- readBin("synthetic-cda.xml", "raw", n = 1048577L)
out <- build_cda_archive(bytes, target = "4.0.1")
out$source_sha256
out$bundle
```

Use optional xml2 and digest libraries installed independently. The strict subset requires CDA namespace, CDA R2 typeId, reserved synthetic document ID root 2.25.0 with DEMO- extension, DEMO title, and selected header sections. This source check is **not** normative CDA R2 or C-CDA schema/template validation. It rejects DTD/entity declarations before parsing and also comments/CDATA (intentional scope restriction), NUL, non-UTF8, non-XML processing instructions, XInclude, malformed XML, excessive bytes/nodes/depth. xml2/libxml uses NONET with no entity expansion, DTD load, recovery, huge mode or XInclude. Negative fixtures test local-file entity, remote external DTD, XInclude, malformed/oversized/deep input and unsupported identifiers/versions. The application depth/node caps operate after bounded XML parse using libxml default parser limits; no claim of formal parser security audit.

Never send real data to this prototype. Source bytes retained in Binary are not anonymized. Real signed documents require original byte preservation with verified custody controls and an independently verified signature under a trust policy. Clinical semantics require explicit CDA/template-to-FHIR mapping, document context, separate Composition and document Bundle rules, terminology, and independent source/target validators. R4B, R5, R6 snapshot and generic v3 messaging are not implemented. See ADR-002 for versioned plan.
