\name{build_hl7v2_oru}
\alias{build_hl7v2_oru}
\title{Build a bounded synthetic ORU R01 R4 laboratory collection preview}
\usage{
build_hl7v2_oru(message, runner, runner_sha256, target = "4.0.1")
}
\arguments{
\item{message}{One synthetic ASCII CR-terminated ER7 HL7 v2.5.1 ORU R01
message, maximum 64 KiB, explicit negotiated field subset. No real data.}
\item{runner}{Trusted local executable with the explicit ORU mode, compiled
from verified source. Windows requires a native .exe and optional processx
(>= 3.8.6); Unix uses existing file-size limits. No automatic download.}
\item{runner_sha256}{Mandatory exact lowercase SHA-256 pin of the trusted
local executable. The executable is copied and checked before invocation.}
\item{target}{Exact R4 version 4.0.1. Other targets fail closed.}
}
\value{A list with original raw synthetic source bytes, exact source and executable
SHA-256, literal JSON envelope and R4 Bundle JSON, explicit transport metadata
omission ledger, local reference check and source order context. Does not return
a parsed numeric resource that could round a decimal. Rejection emits no resource.}
\description{A narrow negotiated MSH, PID, OBR, and 1--16 OBX subset. Explicit
final numeric Glucose LOINC 2345-7 with UCUM mg/dL, or explicitly local synthetic
ST comment; no generic code or unit conversions. Identity derives from the
negotiated OBR filler ID, OBX code and OBX sub-ID tuple. No ambiguous repetitions,
escapes, unknown fields, unsupported statuses, clinical inference or automatic
identity reconciliation.}
\details{Native ER7 parse and mapping, an independent exact source-wire check
in R, and temporary graph closure checks verify accepted output. Numeric
decimal tokens remain literal JSON (bounded nonnegative 18-digit subset);
R numeric conversion is not used for returned output. A local Patient and each
Observation are included in an offline collection Bundle. Order grouping context
and transport fields are not mapped to a DiagnosticReport, clinical timestamps,
specimen or other resources. No network, real patient data, ACK, production
transport, arbitrary terminology/profile validation or clinical approval.
The native executable is a trust boundary, not a sandbox.}
