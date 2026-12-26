\name{build_hl7v2_batch}
\alias{build_hl7v2_batch}
\title{Transform a bounded synthetic ADT batch into R4 previews}
\usage{build_hl7v2_batch(messages, runner, runner_sha256, target = "4.0.1")}
\arguments{
\item{messages}{Plain unnamed list of 1--1000 individual raw or character
scalar synthetic ER7 messages. Each message is at most 1 MiB and the
aggregate message bytes at most 16 MiB. No MLLP splitting or stream
inference is performed.}
\item{runner}{Trusted local Unix executable or Windows .exe built from the exact native
component supporting the FBADT-BATCH-V1 framing protocol.}
\item{runner_sha256}{Required exact lowercase hexadecimal SHA-256 of the
trusted executable. A bounded private copy is checked once and run once.}
\item{target}{Exact R4 version; other targets are unsupported.}
}
\value{A list with exact protocol, version, mapping, executable digest,
identity scope, ledger and same-order records list. Each ledger row is
accepted or rejected with the exact input digest and redacted checked
error code/position (if rejected); rejected record entries are NULL.
Accepted records have the same fields and literal JSON as the
single-message adapter. Invalid invocation, pin, process, frame or
successful-output contract raises an error without partial return.}
\description{Uses explicit binary length-prefixed framing to run one native
process for a bounded synthetic HL7 v2.5.1 ADT A01/A04 batch. Reuses the
single-message conversion, postconditions, independent critical source
field checks and closed graph verification.}
\details{All accepted native candidates sharing a Patient or Encounter local
key within one invocation are rejected with duplicate_batch_identity;
no silent deduplication, patient matching, merge, type relabeling, history
inference or cross-call state. This distinguishes synthetic local identity
from clinical identity. Every accepted frame is bound by its exact source
SHA-256 and verified content; parser rejection codes are redacted and
whitelisted. No external network, model download, server publication or
clinical conformance. Output is bounded at 4 MiB per message, 32 MiB total,
and the subprocess deadline is 60 seconds. Unix uses shell file-size limits;
Windows uses optional processx (>= 3.8.6) raw bounded stdout/stderr pipes,
mandatory hash pin and direct .exe execution. The runner must be trusted:
a hash pin is not a sandbox or provenance certificate. Use synthetic data
only; production ADT transport, ACK, governance and clinical validation
remain out of scope.}
