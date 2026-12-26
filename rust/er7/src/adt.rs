//! Explicit, synthetic-only HL7 v2.5.1 ADT subset -> R4 collection Bundle.
//! Separate from ER7 parsing; not a production converter or full IG mapper.
use fhirbuild_er7::{Message, Segment};

#[derive(Debug, PartialEq, Eq)]
pub struct MappingError {
    pub code: &'static str,
    pub segment: &'static str,
    pub field: usize,
}
pub(crate) fn err(code: &'static str, segment: &'static str, field: usize) -> MappingError {
    MappingError { code, segment, field }
}

pub(crate) fn fields(s: &Segment, name: &'static str, allowed: &[usize]) -> Result<(), MappingError> {
    for (i, f) in s.fields.iter().enumerate() {
        if !f.raw.is_empty() && !allowed.contains(&(i + 1)) {
            return Err(err("unmapped_field", name, i + 1));
        }
    }
    Ok(())
}

// Validate cardinality and all nonempty components before reading values.
pub(crate) fn components<'a>(s: &'a Segment, name: &'static str, n: usize, max: usize)
    -> Result<Vec<Option<&'a str>>, MappingError>
{
    let Some(f) = s.field(n) else { return Ok(vec![None; max]); };
    if f.repetitions.len() != 1 { return Err(err("unsupported_repetition",name,n)); }
    let c = &f.repetitions[0].components;
    if c.len() > max || c.iter().any(|p| p.subcomponents.len() != 1) {
        return Err(err("unsupported_component",name,n));
    }
    let mut out = vec![None; max];
    for (i,p) in c.iter().enumerate() {
        match &p.subcomponents[0] {
            fhirbuild_er7::Atom::Null => return Err(err("explicit_null",name,n)),
            fhirbuild_er7::Atom::Empty => (),
            fhirbuild_er7::Atom::Text{decoded,..} => out[i] = Some(decoded.as_str()),
        }
    }
    Ok(out)
}
pub(crate) fn scalar<'a>(s: &'a Segment,name: &'static str,n: usize) -> Result<Option<&'a str>,MappingError> {
    Ok(components(s,name,n,1)?[0])
}
pub(crate) fn required<'a>(x: Option<&'a str>, s: &'static str,n: usize) -> Result<&'a str,MappingError> {
    x.ok_or_else(||err("missing_required",s,n))
}
pub(crate) fn synthetic_id(x: &str) -> bool {
    x.starts_with("DEMO-") && x.len()>5 && x.len()<=64 &&
    x.bytes().all(|b| b.is_ascii_alphanumeric() || b==b'-' || b==b'.')
}
pub(crate) fn day(x: &str) -> Option<String> {
    if x.len()!=8 || !x.bytes().all(|b| b.is_ascii_digit()) { return None; }
    let y:u32=x[..4].parse().ok()?;
    let m:u32=x[4..6].parse().ok()?;
    let d:u32=x[6..].parse().ok()?;
    let leap=y%4==0 && (y%100!=0 || y%400==0);
    let last=match m {1|3|5|7|8|10|12=>31,4|6|9|11=>30,2 if leap=>29,2=>28,_=>return None};
    if y==0 || d==0 || d>last { return None; }
    Some(format!("{:04}-{:02}-{:02}",y,m,d))
}
pub(crate) fn json(s: &str) -> String {
    let mut r=String::from("\"");
    for c in s.chars() {
        match c {
            '"' => r.push_str("\\\""),
            '\\' => r.push_str("\\\\"),
            c if c.is_control() => r.push_str(&format!("\\u{:04x}",c as u32)),
            c => r.push(c),
        }
    }
    r.push('"'); r
}

pub fn adt_r4(m: &Message) -> Result<String,MappingError> {
    if m.version!="2.5.1" {return Err(err("unsupported_version","MSH",12));}
    let (status,expected_class,r4_class)=match (m.message_type.as_str(),m.trigger.as_str()) {
        ("ADT","A01")=>("in-progress","I","IMP"),
        ("ADT","A04")=>("planned","O","AMB"),
        _=>return Err(err("unsupported_event","MSH",9)),
    };
    if m.segments.len()!=4 || m.segments.iter().map(|s|s.name.as_str()).ne(["MSH","EVN","PID","PV1"]) {
        return Err(err("unsupported_segment_sequence","message",0));
    }
    let (h,e,p,v)=(&m.segments[0],&m.segments[1],&m.segments[2],&m.segments[3]);
    // Local synthetic exchange contract: fixed sender/receiver and test processing.
    fields(h,"MSH",&[1,2,3,4,5,6,7,9,10,11,12,18])?;
    for n in [3,4,5,6] {
        if scalar(h,"MSH",n)?!=Some("DEMO") {return Err(err("synthetic_scope","MSH",n));}
    }
    if scalar(h,"MSH",11)?!=Some("T") {return Err(err("synthetic_scope","MSH",11));}
    if scalar(h,"MSH",12)?!=Some("2.5.1") {return Err(err("unsupported_version","MSH",12));}
    if !synthetic_id(required(scalar(h,"MSH",10)?,"MSH",10)?) {return Err(err("synthetic_scope","MSH",10));}
    if components(h,"MSH",9,3)? != vec![Some("ADT"),Some(m.trigger.as_str()),Some("ADT_A01")] {
        return Err(err("unsupported_structure","MSH",9));
    }
    // Date-only transport/event metadata are validated but not mapped to clinical times.
    if day(required(scalar(h,"MSH",7)?,"MSH",7)?).is_none() {return Err(err("invalid_date","MSH",7));}
    fields(e,"EVN",&[1,2])?;
    if let Some(t)=scalar(e,"EVN",1)? {
        if t!=m.trigger {return Err(err("event_mismatch","EVN",1));}
    }
    if day(required(scalar(e,"EVN",2)?,"EVN",2)?).is_none() {return Err(err("invalid_date","EVN",2));}

    fields(p,"PID",&[1,3,5,7,8])?;
    if scalar(p,"PID",1)?!=Some("1") {return Err(err("invalid_set_id","PID",1));}
    let cx=components(p,"PID",3,5)?;
    let pid=required(cx[0],"PID",3)?;
    if !synthetic_id(pid) || cx[1].is_some() || cx[2].is_some() || cx[3]!=Some("DEMO") || cx[4]!=Some("MR") {
        return Err(err("unsupported_identifier","PID",3));
    }
    let name=components(p,"PID",5,2)?;
    let mut patient=format!("{{\"resourceType\":\"Patient\",\"id\":{},\"identifier\":[{{\"system\":\"https://example.invalid/patient-id\",\"value\":{}}}]",
        json(pid),json(pid));
    if name[0].is_some() || name[1].is_some() {
        let family=required(name[0],"PID",5)?;
        let given=required(name[1],"PID",5)?;
        if !family.starts_with("Demo") || !given.starts_with("Demo") {return Err(err("synthetic_scope","PID",5));}
        patient.push_str(&format!(",\"name\":[{{\"family\":{},\"given\":[{}]}}]",json(family),json(given)));
    }
    if let Some(birth)=scalar(p,"PID",7)? {
        let d=day(birth).ok_or_else(||err("invalid_date","PID",7))?;
        patient.push_str(&format!(",\"birthDate\":{}",json(&d)));
    }
    if let Some(g)=scalar(p,"PID",8)? {
        let fhir=match g {"M"=>"male","F"=>"female","O"=>"other","U"=>"unknown",_=>return Err(err("unmapped_gender","PID",8))};
        patient.push_str(&format!(",\"gender\":{}",json(fhir)));
    }
    patient.push('}');
    fields(v,"PV1",&[1,2,19])?;
    if scalar(v,"PV1",1)?!=Some("1") {return Err(err("invalid_set_id","PV1",1));}
    if scalar(v,"PV1",2)?!=Some(expected_class) {return Err(err("unsupported_class","PV1",2));}
    let cx=components(v,"PV1",19,5)?;
    let vid=required(cx[0],"PV1",19)?;
    if !synthetic_id(vid) || cx[1].is_some() || cx[2].is_some() || cx[3]!=Some("DEMO") || cx[4]!=Some("VN") {
        return Err(err("unsupported_identifier","PV1",19));
    }
    let encounter=format!("{{\"resourceType\":\"Encounter\",\"id\":{},\"identifier\":[{{\"system\":\"https://example.invalid/visit-id\",\"value\":{}}}],\"status\":{},\"class\":{{\"system\":\"http://terminology.hl7.org/CodeSystem/v3-ActCode\",\"code\":{}}},\"subject\":{{\"reference\":{}}}}}",
        json(vid),json(vid),json(status),json(r4_class),json(&format!("Patient/{pid}")));
    Ok(format!("{{\"target\":\"4.0.1\",\"mapping\":\"synthetic-adt-v1\",\"unmapped\":[],\"transportMetadataNotMapped\":[\"MSH-1..7\",\"MSH-10..12\",\"MSH-18\",\"EVN-1..2\",\"PID-1\",\"PV1-1\"],\"bundle\":{{\"resourceType\":\"Bundle\",\"type\":\"collection\",\"entry\":[{{\"fullUrl\":{},\"resource\":{patient}}},{{\"fullUrl\":{},\"resource\":{encounter}}}]}}}}",
        json(&format!("https://example.invalid/fhir/Patient/{pid}")),json(&format!("https://example.invalid/fhir/Encounter/{vid}"))))
}
