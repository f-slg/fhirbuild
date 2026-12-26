# Windows R–Rust ADT bridge development candidate

Exact tested revision `b235239855e0c7a101f4dcd6d7298ef8d6f5812d` from integrated development `5d9c4b6a7c03db4170782bd53c7e37a344498c77`. [CI run 52002337836](https://github.com/f-slg/fhirbuild/actions/runs/52002337836): **2/2 jobs succeeded** with exact core af19 and views8c5f. No main/release changes.

| Actual runner | Native R 100-message synthetic workload | Test expectations | Ordinary source package check |
| --- | --- | --- | --- |
| Windows x86_64 MSVC, R 4.6.2 UCRT, processx 3.10.0 | 75 accepted, 25 rejected; exact single-message parity and replay | 532 batch + 37 single + 17 Windows capture/cap/pin expectations (586 aggregate), no skips | 0 errors, 0 warnings, 0 notes |
| Linux x86_64, R 4.6.2 | 75 accepted, 25 rejected; exact single-message parity and replay | 532 batch + 36 single (568 aggregate); Windows-only cap test intentionally skipped | Not rerun |

Locked Rust build, tokenizer checks and original native ADT/batch CLI checks also passed both platforms. The R harness explicitly uses 100-message smoke, not the older independent 100+1000 benchmark. One observed batch vs single-message timing: Windows 0.670s vs 3.780s; Linux 0.409s vs 1.860s. No production throughput prediction. macOS Unix transport not changed; independent macOS proof from previous [cross-platform run 51999014869](https://github.com/f-slg/fhirbuild/actions/runs/51999014869) remains distinct, not re-executed on this revision.

## Windows safety contract

Both single and batch require a caller-approved locally trusted native .exe and exact lowercase SHA-256 on Windows. The executable is copied under a fresh temporary folder, hash checked **on the copy**, PE magic checked, directly invoked without cmd.exe or shell interpolation via optional processx >=3.8.6. Input is bounded and supplied as binary file. The runner's stdout/stderr are separate raw pipes, read by polling in finite chunks; before each write, stdout is checked against 4MiB single/32MiB aggregate batch, stderr against 8KiB, and the process has an elapsed deadline of 10s single/60s batch. Over-limit, timeout, launch/contract failure or interruption gives no partial return; cleanup attempts to terminate process tree/direct process and closes files. Existing input hashes, per-frame hashes, strict length/count/trailing-byte rules, graph closure, source semantic field checks and identity-conflict rejection remain unchanged. Unix retains its original shell file limit and legacy optional single pin. Optional Windows processx availability/version/API failure is fail-closed.

Test-only faulty native executable compiled from pinned repository source exercises actual malicious/truncated/counterfeit frame conditions, UTF-8 and NUL refusal, stale digest and relabelled source values, duplicate identities, wrong pin, non-PE input, oversized stdout/stderr and a real short wall-clock timeout. Fixture raw bytes and synthetic IDs aren't included in error output. No untrusted downloaded exe, no automatic executable installation, no artifacts or PHI.

**Important boundary:** SHA pin verifies identity against caller-approved bytes, not code signing/provenance or sandboxing. A malicious executable can still use its host privileges, spawn unrelated processes or write its own files; the bounded Windows pipe transport limits captured output and duration, not arbitrary host filesystem/CPU quotas. Windows process tree cleanup is best effort via processx; the supplied known trusted native component has no child process or external network behavior. The local temp directory depends on user's OS ACL; this is strictly a synthetic development adapter, not permission to process clinical PHI. No HL7 universal converter, server, institutional/government approval or clinical profile validation claim.

Transport primary API: [processx direct process and binary output](https://processx.r-lib.org/reference/process.html).
