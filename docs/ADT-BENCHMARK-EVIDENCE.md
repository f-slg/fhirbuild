# Native ADT synthetic benchmark evidence

Code commit: `a8b50f3d8fd950cced86481969e87273fad03371`  
CI: [synthetic-adt-bulk run 51967650703](https://github.com/f-slg/fhirbuild/actions/runs/51967650703), success. Rust 1.100.1, Ubuntu hosted runner, release mode. All sizes repeated three times with matching deterministic output fingerprints.

| Messages per repetition | Accepted | Expected rejects | Unique resource IDs | Median seconds | Messages/s | Peak RSS KiB | FNV-1a 64 digest |
|---:|---:|---:|---:|---:|---:|---:|---|
| 1,000 | 750 | 250 | 1,500 | 0.017201 | 58,134.63 | 2,576 | 43aa123d8bc62228 |
| 10,000 | 7,500 | 2,500 | 15,000 | 0.171102 | 58,444.52 | 3,984 | ee4991c2efb77b41 |
| 100,000 | 75,000 | 25,000 | 150,000 | 1.844449 | 54,216.72 | 16,680 | bc76f5f5b9d6841b |

333,000 message processing attempts across three sizes and repetitions. At largest size each of five expected reject categories had exactly 5,000 records; every accepted record checked for resource ID/reference and metadata omission accounting. Verification asserts output contract strings and IDs, not independent FHIR profile validation. The earlier [native CLI suite](https://github.com/f-slg/fhirbuild/actions/runs/51967520885) passed 16 JSON contract cases plus tokenizer tests.

**Boundaries:** Generation + native parse/map/audit timed, no IO, persistence, networking, R entry parity, external JSON decoding, terminology service or official FHIR profile validation. Synthetic contract only, not a clinical/government SLA. FNV is not a cryptographic integrity mechanism. No artifacts or personal data. See ADT-BENCHMARK.md for reproduction and ADR-002 for wider protocol boundaries. Government readiness additionally requires independently confirmed source/target profiles, security/privacy assessment, operational governance, workload/pilot acceptance and independent validation.
