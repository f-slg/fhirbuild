mod adt;
use std::io::{self,Read};
use fhirbuild_er7::{Limits,parse_er7};
use sha2::{Digest,Sha256};
fn main() {
    let limits=Limits::default();
    let mut input=Vec::new();
    if io::stdin().lock().take(limits.max_bytes as u64+1).read_to_end(&mut input).is_err() {
        eprintln!("{{\"error\":\"input_io\"}}"); std::process::exit(2);
    }
    let msg=match parse_er7(&input,limits) {
        Ok(m)=>m,
        Err(e)=>{
            let segment=e.segment.map(|n|n.to_string()).unwrap_or("null".into());
            let field=e.field.map(|n|n.to_string()).unwrap_or("null".into());
            eprintln!("{{\"error\":\"{:?}\",\"segmentIndex\":{},\"field\":{}}}",e.code,segment,field);
            std::process::exit(2);
        }
    };
    match adt::adt_r4(&msg) {
        Ok(result)=>println!("{{\"input_sha256\":\"{:x}\",{}", Sha256::digest(&input), &result[1..]),
        Err(e)=>{
            eprintln!("{{\"error\":\"{}\",\"segment\":\"{}\",\"field\":{}}}",e.code,e.segment,e.field);
            std::process::exit(2);
        }
    }
}
