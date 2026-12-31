\name{build_v3_patient_add}
\alias{build_v3_patient_add}
\title{Convert a narrowly restricted synthetic HL7 V3 add payload}
\usage{
build_v3_patient_add(document, target = "4.0.1")
}
\arguments{
  \item{document}{Raw UTF-8 bytes of one synthetic, bare PRPA_IN201301UV02 XML interaction.}
  \item{target}{Exactly the FHIR R4 release string \code{"4.0.1"}.}
}
\value{
A list containing an R4 Patient resource, an opaque source envelope with
original XML bytes in Base64 and SHA-256, and an explicit mapping/loss ledger.
}
\description{
Offline experimental adapter for a small synthetic subset of IHE ITI-44.
Rejects unsupported fields and interactions, DTD, processing instructions,
foreign namespaces and non-synthetic identifiers. No network communication.
}
\details{
This is a restricted local grammar, not full HL7 V3 or IHE validation,
patient matching, or registry operation. The output deliberately omits the
FHIR logical identifier and provider/custodian semantics. Source preservation
is not lossless semantic conversion. The provenance envelope is not a FHIR
Provenance resource. Never submit real patient data. See
\url{https://profiles.ihe.net/ITI/TF/Volume2/ITI-44.html} and
\url{https://hl7.org/fhir/R4/patient.html} for the public reference materials.
}
