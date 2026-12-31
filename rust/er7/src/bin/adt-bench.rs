//! Synthetic in-process regression benchmark. No clinical data, network or file I/O.
#[path="../adt.rs"]
mod adt;
use fhirbuild_er7::{parse_er7,Limits};
use std::{collections::{HashSet,BTreeMap},time::Instant};

fn fixture(i:usize) -> (String,Option<&'static str>) {
    let (event,class)=if i%2==0 {("A01","I")} else {("A04","O")};
    let mut msh=format!("MSH|^~\\&|DEMO|DEMO|DEMO|DEMO|20261226||ADT^{event}^ADT_A01|DEMO-M{i}|T|2.5.1");
    let evn=format!("EVN|{event}|20261226");
    let mut pid=format!("PID|1||DEMO-P{i}^^^DEMO^MR||DemoFamily^DemoGiven||20000229|F");
    let mut pv1=format!("PV1|1|{class}{}DEMO-V{i}^^^DEMO^VN","|".repeat(17));
    let expected=match i%20 {
        0=>{pid.push_str("|OTHER"); Some("unmapped_field")},
        1=>{pid=pid.replace("20000229","19000229"); Some("invalid_date")},
        2=>{pv1=pv1.replace("DEMO-V","NOT-DEMO-V"); Some("unsupported_identifier")},
        3=>{msh=msh.replace("2.5.1","2.7"); Some("unsupported_version")},
        4=>{msh=msh.replace("^~\\&","^^\\&"); Some("InvalidDelimiters")},
        _=>None,
    };
    (format!("{msh}\r{evn}\r{pid}\r{pv1}\r"),expected)
}

fn digest_bytes(mut h:u64,s:&str)->u64 {
    for b in s.bytes().chain(std::iter::once(0)) {
        h^=u64::from(b); h=h.wrapping_mul(0x100000001b3);
    }
    h
}

fn once(n:usize)->(u64,usize,usize,BTreeMap<String,usize>,f64) {
    let start=Instant::now();
    let mut result_digest=0xcbf29ce484222325;
    let mut seen=HashSet::with_capacity(n*2);
    let mut accepted=0;
    let mut rejected=0;
    let mut ledger=BTreeMap::<String,usize>::new();
    for i in 0..n {
        let (input,expected)=fixture(i);
        let result=parse_er7(input.as_bytes(),Limits::default())
            .map_err(|e|format!("{:?}",e.code))
            .and_then(|m|adt::adt_r4(&m).map_err(|e|e.code.to_owned()));
        match (expected,result) {
            (None,Ok(json))=>{
                accepted+=1;
                // Verify contract across all accepted records, not a sample.
                assert!(json.contains(&format!("\"resourceType\":\"Patient\",\"id\":\"DEMO-P{i}\"")));
                assert!(json.contains(&format!("\"resourceType\":\"Encounter\",\"id\":\"DEMO-V{i}\"")));
                assert!(json.contains(&format!("\"reference\":\"Patient/DEMO-P{i}\"")));
                assert!(json.contains(&format!("\"fullUrl\":\"https://example.invalid/fhir/Patient/DEMO-P{i}\"")));
                assert!(json.contains(&format!("\"fullUrl\":\"https://example.invalid/fhir/Encounter/DEMO-V{i}\"")));
                assert!(json.contains("\"unmapped\":[]"));
                assert!(json.contains("\"transportMetadataNotMapped\":"));
                assert!(seen.insert(format!("Patient/DEMO-P{i}")));
                assert!(seen.insert(format!("Encounter/DEMO-V{i}")));
                *ledger.entry("accepted_transport_metadata_not_mapped".into()).or_default()+=1;
                result_digest=digest_bytes(result_digest,&json);
            }
            (Some(code),Err(actual))=>{
                assert_eq!(actual,code);
                rejected+=1;
                *ledger.entry(actual.clone()).or_default()+=1;
                result_digest=digest_bytes(result_digest,&actual);
            }
            // Do not dump input or output records in diagnostics.
            _=>panic!("unexpected classification at synthetic record {i}"),
        }
    }
    assert_eq!(accepted+rejected,n);
    assert_eq!(seen.len(),accepted*2);
    assert_eq!(ledger.values().sum::<usize>(),n);
    (result_digest,accepted,rejected,ledger,start.elapsed().as_secs_f64())
}

fn main() {
    let n:usize=std::env::args().nth(1).expect("usage: adt-bench 1000|10000|100000").parse().expect("invalid size");
    assert!([1000,10000,100000].contains(&n));
    let mut times=Vec::new();
    let mut prior=None;
    for _ in 0..3 {
        let (digest,accepted,rejected,ledger,t)=once(n);
        let record=(digest,accepted,rejected,ledger);
        if let Some(p)=&prior {assert_eq!(p,&record);}
        prior=Some(record); times.push(t);
    }
    times.sort_by(f64::total_cmp);
    let (digest,accepted,rejected,ledger)=prior.unwrap();
    let fields=ledger.iter().map(|(k,v)|format!("\"{k}\":{v}")).collect::<Vec<_>>().join(",");
    println!("{{\"messages\":{n},\"repetitions\":3,\"accepted\":{accepted},\"rejected\":{rejected},\"unique_ids\":{},\"digest_fnv1a64\":\"{digest:016x}\",\"median_seconds\":{:.6},\"median_messages_per_second\":{:.2},\"scope\":\"generation+parse+map+audit; no I/O or FHIR profile validation\",\"ledger\":{{{fields}}}}}",accepted*2,times[1],n as f64/times[1]);
}
