# Synthetic bulk contract benchmark

Run in-process with identical generated workload three times for each size (1k/10k/100k). Release mode. 75% accepted synthetic ADT, 25% intentional rejection across five categories per 20 messages. Each accepted record checks both unique IDs, resolvable subject/fullUrl, no unmapped fields, and explicit administrative metadata omission. Every rejection must match its expected reason; accepted + rejected equals input count. Stable ordered FNV-1a 64-bit digest (noncryptographic regression fingerprint) across three repeats; outputs are not persisted and diagnostics do not contain input records.

```sh
cargo build --release --manifest-path rust/er7/Cargo.toml --bin adt-bench
for n in 1000 10000 100000; do
  /usr/bin/time -f 'peak_RSS_KiB=%M' rust/er7/target/release/adt-bench "$n"
done
```

Wall time includes generated input, parsing, mapping and assertions/digest; excludes compile, external JSON parse, network, database, R boundary, HAPI/profile validation, disk persistence. Peak process RSS includes runtime and verification HashSet; it is not per-record allocation. Timing is runner-specific, not SLA or guaranteed production capacity. The benchmark is limited to this fixed synthetic local ADT contract and cannot establish government/clinical readiness. CI adds no artifacts or caches. Independent official FHIR validation, actual source-profile mapping, authorization, audit controls, failure/rollback/ACK/transport, operational limits, privacy, terminology, R parity and pilot acceptance still required.
