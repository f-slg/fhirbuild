# Bounded synthetic ADT batch transport (experimental)

This opt-in path complements the existing single-message `build_hl7v2()` API without changing its accepted mapping. It processes only the same synthetic HL7 v2.5.1 ADT A01/A04 subset to R4 4.0.1 collection Bundles.

```r
runner <- "rust/er7/target/release/fhirbuild-er7"
# Verify authenticity of the executable separately; this hash is the exact
# trusted binary pin, not an independent signature or trust certificate.
pin <- digest::digest(runner,file=TRUE,algo="sha256")
# msgs must be a plain unnamed list of separate synthetic ER7 messages.
result <- build_hl7v2_batch(msgs, runner, pin)
result$ledger
```

Build the local runner explicitly using `cargo build --locked --release --manifest-path rust/er7/Cargo.toml --bin fhirbuild-er7`. No automatic installs, model downloads or network use at runtime.

## Framing contract

The R wrapper copies, verifies and executes the trusted local binary once. The explicit native option is `--batch-v1`. Input is bytes, not a concatenated MLLP session: header ASCII `FBADT-BATCH-V1\n`, unsigned big-endian u32 message count, then each u32 byte length and exactly those message bytes. Limits: count 1–1,000; messages 1 byte–1 MiB; 16 MiB aggregate message bytes. The native process verifies boundaries and trailing EOF, and buffers only size-bounded output until all input framing passes.

Output ASCII header `FBADT-RESULT-V1\n`, u32 count, then per record a status byte (0 mapped, 1 rejected), exactly 32 raw SHA-256 bytes of that input, u32 payload length and literal UTF-8 JSON bytes with one terminal LF. The payload equals the corresponding single-message CLI JSON (accepted stdout or parser/mapping error diagnostic). Per-frame max 4 MiB, aggregate frame stream max 32 MiB including framing; rejected payload max 8 KiB at R boundary. The wrapper requires exact count, source hash at each ordered frame, strict boundaries, UTF-8, no NUL/extra internal lines/trailing bytes and no stderr; a successful record must pass the unchanged single-message R resource/graph and source-field checks, including patient/visit IDs, family/given name, date, gender, status/class and references. A rejected frame exposes only known static error code and checked positions. Malformed framing/output, pin mismatch, process failure/deadline or any successful-output contract failure aborts the invocation with no partial result.

All candidates sharing a Patient or Encounter local key with another mapped candidate **in the invocation** are marked rejected with `duplicate_batch_identity`, and all their previews removed. This conservative fixture policy is not patient matching, clinical reconciliation, cross-call duplicate tracking or a decision about legitimate patient history. No merging or silent choice is performed. An invocation returns exactly one ledger row per bounded input only after process and output contracts pass. Invalid request shape/size rejects the invocation before runner launch.

No external traffic, PHI, clinical equivalence, FHIR conformance or publishing claimed. Binary trust is required; file hash pins do not sandbox arbitrary executables. Additional institutional pilots, real message/profile-specific validation, transport/ACK, authorization, reconciliation and governance are out of scope.

## Verification

The dedicated CI builds the locked Rust runner, verifies original single-message CLI/tests plus native batch parity/framing rejects, then runs the installed R batch/single-message API tests in a network-disabled namespace. It exercises deterministic replay and exact accepted JSON/parsed and rejected-code comparisons for the same 100 and 1,000 synthetic mixed messages. Timings are observed elapsed wall time for the two R entry points including their own copy/pin, subprocess, parsing and validation work; no throughput SLA, clinical readiness or competitor performance comparison. No published binary/artifact is created.
