// CI-only intentionally faulty executable. Never shipped in R source package.
// All payloads/modes are test-owned synthetic bytes. This verifies the actual
// Windows R pipe transport's hostile-output limits without shell scripts.
use std::io::{self, Read, Write};
use std::time::Duration;
fn main() {
    let mut input = Vec::new();
    let _ = io::stdin().take(17*1024*1024).read_to_end(&mut input);
    let mode = std::env::var("FHIRBUILD_QA_FAKE_MODE").unwrap_or_default();
    if mode == "exit124" { std::process::exit(124); }
    if mode == "sleep" { std::thread::sleep(Duration::from_secs(3)); return; }
    if mode == "stderr-flood" {
        let _ = io::stderr().write_all(&vec![b'X'; 8193]); return;
    }
    if mode == "stdout-flood" {
        let mut out=io::stdout().lock();
        let bytes=[b'X';65536];
        // 33MiB maximum generated test data; parent should kill much earlier.
        for _ in 0..528 {
            if out.write_all(&bytes).is_err() { return; }
        }
        return;
    }
    if mode == "stderr-nul" { let _=io::stderr().write_all(&[0]); }
    if let Some(path)=std::env::var_os("FHIRBUILD_QA_FAKE_PAYLOAD") {
        let mut f=std::fs::File::open(path).expect("test-owned payload");
        let _=io::copy(&mut f,&mut io::stdout().lock());
    }
}
