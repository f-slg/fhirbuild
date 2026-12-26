\name{build_hl7v2}
\alias{build_hl7v2}
\title{Convert a synthetic HL7 v2 ADT message using an explicit local runner}
\usage{
build_hl7v2(message, runner, target = "4.0.1", runner_sha256 = NULL)
}
\arguments{
\item{message}{A single character string or raw vector containing one synthetic,
CR-terminated HL7 v2.5.1 ER7 message, up to 1 MiB. Never provide real patient data.}
\item{runner}{Path to a trusted, locally compiled fhirbuild-er7 executable
from the documented experiment branch. No automatic installation or download.}
\item{target}{Exact FHIR target version. Only \code{"4.0.1"} is implemented.}
\item{runner_sha256}{Exact SHA-256 pin of the locally trusted executable. Mandatory on Windows;
optional for backward compatibility on Unix.}
}
\value{A list containing target version, mapping revision, unmapped ledger,
administrative metadata omission ledger, a parsed collection Bundle, and
exact input SHA-256, runner SHA-256, and original JSON envelope.}
\description{Experimental opt-in API for a strictly limited synthetic ADT A01
or A04 message, yielding Patient and Encounter resources. This is not
a generic HL7 v2 converter, messaging Bundle, or clinical validator.}
\details{The R adapter uses a local temporary directory with restricted
permissions on Unix, bounded input, a ten-second process timeout, bounded
results from a trusted runner, and a separate graph contract check. It
cleans temporary files on exit. Structured errors omit raw input and runner
diagnostics. The native executable is a trust boundary. Requires digest;
Unix uses a shell file-size limit, Windows uses optional processx (>= 3.8.6)
raw bounded stdout/stderr pipes and direct pinned .exe execution with no shell.
Checks input hash and critical source fields using canonical
ER7 delimiters. A hostile executable can bypass or abuse its own execution
privileges and must not be used. No data is uploaded.
Other versions and unsupported source structures fail closed.}
