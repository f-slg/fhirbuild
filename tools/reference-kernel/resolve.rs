// QA-only synthetic normalized reference kernel; safe std library, no unsafe.
use std::{env,fs::File,io::{self,Read,Write},process};
const MAX_BYTES:usize=64*1024*1024;
const MAX_KEYS:usize=200_000;
const MAX_REFS:usize=400_000;
const MAX_LINE:usize=384;
fn id_ok(s:&str)->bool {
    !s.is_empty() && s.len()<=64 &&
    s.bytes().all(|b| b.is_ascii_alphanumeric()||b==b'.'||b==b'-')
}
fn key_ok(s:&str)->bool {
    ["Patient/","Encounter/","Observation/","Immunization/","DiagnosticReport/"]
        .iter().any(|&prefix| s.strip_prefix(prefix).is_some_and(id_ok))
}
fn external_ok(s:&str)->bool {s.strip_prefix("https://example.invalid/external/").is_some_and(id_ok)}
fn count_key(keys:&[&str],s:&str)->u8 {
    let i=keys.partition_point(|&v| v<s);
    if keys.get(i)!=Some(&s) {0} else if keys.get(i+1)==Some(&s) {2} else {1}
}
fn kstatus(keys:&[&str],s:&str)->&'static str {
    if !key_ok(s) {"invalid_key"} else if count_key(keys,s)==2 {"duplicate_key"} else {"unique"}
}
fn rstatus(keys:&[&str],s:&str,t:&str)->&'static str {
    if !key_ok(s) {return "invalid_source";}
    match count_key(keys,s) {0=>return "missing_source",2=>return "duplicate_source",_=>{}}
    if external_ok(t) {return "external";}
    if !key_ok(t) {return "invalid_target";}
    match count_key(keys,t){0=>"missing_target",2=>"duplicate_target",_=>"resolved"}
}
fn run()->Result<(),()> {
    let mut args=env::args_os();args.next();
    let path=args.next().ok_or(())?;if args.next().is_some(){return Err(());}
    let mut bytes=Vec::new();
    File::open(path).map_err(|_|())?.take(MAX_BYTES as u64+1)
      .read_to_end(&mut bytes).map_err(|_|())?;
    if bytes.is_empty()||bytes.len()>MAX_BYTES||bytes.last()!=Some(&b'\n')
      ||bytes.iter().any(|&b|b!=b'\t'&&b!=b'\n'&&!(32..=126).contains(&b)){return Err(());}
    let text=std::str::from_utf8(&bytes).map_err(|_|())?;
    let mut keys:Vec<&str>=Vec::new();let mut refs:Vec<(&str,&str)>=Vec::new();
    for line in text.split_terminator('\n') {
        if line.len()>MAX_LINE{return Err(());}
        let mut p=line.split('\t');
        match p.next() {
            Some("K") if refs.is_empty()&&keys.len()<MAX_KEYS => {
                let s=p.next().ok_or(())?;if p.next().is_some(){return Err(());}
                keys.push(s);
            }
            Some("R") if !keys.is_empty()&&refs.len()<MAX_REFS => {
                let s=p.next().ok_or(())?;let t=p.next().ok_or(())?;
                if p.next().is_some(){return Err(());}refs.push((s,t));
            }
            _=>return Err(())
        }
    }
    if keys.is_empty(){return Err(());}
    let mut sorted:Vec<&str>=keys.iter().copied().filter(|s|key_ok(s)).collect();
    sorted.sort_unstable();
    let stdout=io::stdout();let mut out=io::BufWriter::new(stdout.lock());
    for(i,s) in keys.iter().enumerate(){writeln!(out,"K\t{}\t{}",i+1,kstatus(&sorted,s)).map_err(|_|())?;}
    for(i,(s,t)) in refs.iter().enumerate(){writeln!(out,"R\t{}\t{}",i+1,rstatus(&sorted,s,t)).map_err(|_|())?;}
    out.flush().map_err(|_|())?;
    Ok(())
}
fn main(){if run().is_err(){process::exit(2);}}
