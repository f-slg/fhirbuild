\name{build_cda_archive}
\alias{build_cda_archive}
\title{Archive a synthetic CDA R2 document as FHIR R4 Binary and DocumentReference}
\usage{
build_cda_archive(document, target = "4.0.1")
}
\arguments{
\item{document}{Raw vector (maximum 1 MiB) containing synthetic UTF-8 CDA R2 XML.
Only the reserved synthetic identifier contract is accepted. Never provide real patient documents.}
\item{target}{Exact FHIR target version. Only \code{"4.0.1"} is implemented.}
}
\value{An audit envelope with original byte count, SHA-256, signature flags,
loss ledger, and collection Bundle containing DocumentReference and Binary.}
\description{An experimental opaque archive, not semantic CDA-to-FHIR
conversion, derivation of a Composition, signature verification, or profile validation.}
\details{Requires optional packages xml2 and digest. Rejects all markup
declarations including DTD, entity declarations, comments and CDATA, non-UTF-8,
non-XML processing instructions, XInclude, invalid XML, unsupported root and
source type, and oversized/deep input. Network resolution is disabled.
Binary contains exact original bytes. R4 Attachment.hash is SHA-1 as specified;
the audit envelope separately holds SHA-256. The original signature is neither
verified nor transferred. No patient/clinical semantics are inferred.
The reserved example identifiers are not de-identification; synthetic input only.}
