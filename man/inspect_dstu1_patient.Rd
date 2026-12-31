\name{inspect_dstu1_patient}
\alias{inspect_dstu1_patient}
\title{Inspect a restricted synthetic DSTU1 Patient JSON payload}
\usage{
inspect_dstu1_patient(payload, profile, synthetic_id, version = "0.0.82")
}
\arguments{
\item{payload}{Raw UTF-8 bytes of a synthetic DSTU1 Patient JSON object,
up to 1 MiB.}
\item{profile}{Raw exact official archived Patient Profile JSON bytes,
up to 4 MiB.}
\item{synthetic_id}{External DEMO- identifier for this test only;
not inserted into the legacy Patient wire object.}
\item{version}{Exact archived DSTU1 version 0.0.82.}
}
\value{Release, source/profile hash, payload hash, accepted flag, checked
field/type/cardinality metadata, and explicit limitations.}
\description{Separate experimental legacy inspector using the original
Profile resource (not StructureDefinition). Only birthDate, active, deceased
Boolean/dateTime and multipleBirth Boolean/integer primitive fields are accepted.}
\details{No downloads, data transmission, mutation, resource construction,
complex datatype parsing, narrative, terminology, invariants or clinical
validation. Exact observed official source SHA-256 is required. Modern id
in body and unimplemented legacy CodeableConcept gender fail closed. The
archived Profile has no internal version marker; its release association is
from official archive URL and exact observed byte digest, not a signature.}
