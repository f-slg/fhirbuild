# Opt-in R API: native synthetic ADT

Compile the trusted Rust component from this experiment branch locally (no package install downloads it). R package installation and native compilation are separate.

```sh
cargo build --release --manifest-path rust/er7/Cargo.toml --bin fhirbuild-er7
R CMD INSTALL .
```

```r
library(fhirbuild)
hl7 <- paste0(paste(c(
  "MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^A01^ADT_A01|DEMO-MSG|T|2.5.1",
  "EVN|A01|20261226",
  "PID|1||DEMO-P^^^DEMO^MR||DemoFamily^DemoGiven||20000229|F",
  paste0("PV1|", paste(c("1", "I", rep("", 16), "DEMO-V^^^DEMO^VN"), collapse = "|"))
), collapse = "\r"), "\r")
out <- build_hl7v2(hl7, runner = "rust/er7/target/release/fhirbuild-er7",
                   target = "4.0.1")
out$bundle
```

The R wrapper invokes the exact local executable with one bounded input, verifies target/mapping/ledger shape and the two synthetic resources, identifiers, fullUrl and graph references; it returns parsed Bundle and raw envelope JSON. No network. It rejects unsupported target versions upfront (including R6 snapshot). Error class fhirbuild_hl7v2_error includes only a whitelisted code and optional safe segment/field. It uses private temporary files, removes them on exit, and applies a ten-second timeout. Input maximum 1 MiB; read-back limits 4 MiB stdout / 8 KiB stderr. These are not an operating-system sandbox or hard write quota; trust the executable and use only synthetic messages. Linux CI exercises the compiled CLI and package wrapper; Windows/macOS native integration remains unverified.

## Schema catalog boundary

The 143 R4 types discovered via fhirviews candidate metadata describe row construction, not validated source conversion or all cross-version behavior. Use a dedicated version-pinned schema catalog for per-release StructureDefinitions, datatypes, required elements, references, choice fields, cardinalities, terminology, profiles and differential/snapshot provenance. A converter dispatch registry must additionally choose explicit source protocol version/trigger/interaction/template + target exact version/profile and mapping revision. No reuse of R4 output by relabeling. Bundle, Parameters and Binary are containers or special-purpose payloads, not ordinary source rows: use context-aware entry/parameter/content handling and separate validation. CDA, v3, ORU, R4B/R5/R6 and legacy models need independent mapping fixtures/validation. This API has no clinical validation or government-readiness claim.

## Hardened experimental runner contract

The R adapter now requires Unix `/bin/sh` and optional digest. It copies the trusted executable into a private directory, records its exact SHA-256, optionally verifies the caller pin `runner_sha256`, and sets an OS file-size limit (`ulimit -f 8192`, units depend on shell; at most 8 MiB regular files on usual POSIX shells) before launch. Ten-second process timeout and post-exit read limits still apply; this is not a general hostile-process sandbox. Successful CLI envelope includes SHA-256 of exact input bytes, checked independently in R; R independently matches canonical-delimiter source PID-3, PV1-19, family/given, birthDate, gender and ADT trigger/class/status. Noncanonical delimiters are supported by tokenizer but not this stricter R source contract. Literal JSON parser never interprets runner output as a filename or URL. Regressions exercise stale response, relabeled stale digest, wrong binary pin, and URL/file text. Names and all clinical data remain synthetic; no production claims or signature authentication. Any future institutional mode must require an independently approved executable digest (prototype pin is optional). Existing earlier 16-case native benchmark results predate this separate wrapper hardening.
