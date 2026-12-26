//! One explicitly negotiated synthetic v2.5.1 ORU^R01 -> R4 lab subset.
//! Not a general ORU, terminology, specimen or diagnostic-report converter.
use fhirbuild_er7::{Message,Delimiters};
use sha2::{Digest,Sha256};
use std::collections::HashSet;
use crate::adt::{MappingError,err,fields,components,scalar,required,synthetic_id,day,json};

const MAX_OBX: usize = 16;
fn decimal(x:&str)->bool {
    let mut pieces=x.split('.');
    let whole=pieces.next().unwrap_or("");
    let frac=pieces.next();
    if pieces.next().is_some() || whole.is_empty() ||
        (whole.len()>1 && whole.starts_with('0')) ||
        !whole.bytes().all(|b|b.is_ascii_digit()) {return false;}
    let f=frac.unwrap_or("");
    if frac.is_some() && (f.is_empty() || !f.bytes().all(|b|b.is_ascii_digit())) {return false;}
    // Bounded nonnegative lexical subset: never parse via floating point.
    whole.len()+f.len()<=18
}
fn demo_text(x:&str)->bool {
    x.starts_with("Demo") && x.len()<=256 &&
        x.bytes().all(|b|b.is_ascii_alphanumeric() || b" ._-".contains(&b))
}
pub fn oru_r4(m:&Message)->Result<String,MappingError>{
    if m.version!="2.5.1" {return Err(err("unsupported_version","MSH",12));}
    if m.message_type!="ORU" || m.trigger!="R01" {return Err(err("unsupported_event","MSH",9));}
    let canonical=Delimiters{field:'|',component:'^',repetition:'~',escape:'\\',subcomponent:'&'};
    if m.delimiters!=canonical || m.charset!="ASCII" {return Err(err("unsupported_transport","MSH",2));}
    if m.segments.len()<4 || m.segments.len()>3+MAX_OBX ||
        m.segments[0].name!="MSH" || m.segments[1].name!="PID" || m.segments[2].name!="OBR" ||
        m.segments[3..].iter().any(|s|s.name!="OBX") {
        return Err(err("unsupported_segment_sequence","message",0));
    }
    // Explicitly refuse even recognized separator escapes in this narrow
    // mapping; this makes independent R source verification unambiguous.
    for (si,s) in m.segments.iter().enumerate() {
        let name=match si{0=>"MSH",1=>"PID",2=>"OBR",_=>"OBX"};
        for (fi,f) in s.fields.iter().enumerate() {
            if !(si==0 && fi==1) && f.raw.contains('\\') {
                return Err(err("unsupported_escape_scope",name,fi+1));
            }
        }
    }
    let (h,p,o)=(&m.segments[0],&m.segments[1],&m.segments[2]);
    fields(h,"MSH",&[1,2,3,4,5,6,7,9,10,11,12,18])?;
    for n in [3,4,5,6] {
        if scalar(h,"MSH",n)?!=Some("DEMO") {return Err(err("synthetic_scope","MSH",n));}
    }
    if scalar(h,"MSH",11)?!=Some("T") || !synthetic_id(required(scalar(h,"MSH",10)?,"MSH",10)?) {
        return Err(err("synthetic_scope","MSH",11));
    }
    if components(h,"MSH",9,3)?!=vec![Some("ORU"),Some("R01"),Some("ORU_R01")] {
        return Err(err("unsupported_structure","MSH",9));
    }
    if day(required(scalar(h,"MSH",7)?,"MSH",7)?).is_none(){return Err(err("invalid_date","MSH",7));}
    fields(p,"PID",&[1,3])?;
    if scalar(p,"PID",1)?!=Some("1"){return Err(err("invalid_set_id","PID",1));}
    let cx=components(p,"PID",3,5)?;
    let pid=required(cx[0],"PID",3)?;
    if !synthetic_id(pid)||cx[1].is_some()||cx[2].is_some()||cx[3]!=Some("DEMO")||cx[4]!=Some("MR"){
        return Err(err("unsupported_identifier","PID",3));
    }
    fields(o,"OBR",&[1,3,4])?;
    if scalar(o,"OBR",1)?!=Some("1"){return Err(err("invalid_set_id","OBR",1));}
    let filler=components(o,"OBR",3,2)?;
    let order=required(filler[0],"OBR",3)?;
    if !synthetic_id(order)||filler[1]!=Some("DEMO"){return Err(err("unsupported_identifier","OBR",3));}
    if components(o,"OBR",4,3)?!=vec![Some("DEMO-LAB"),Some("Demo lab panel"),Some("L")]{
        return Err(err("unsupported_order_code","OBR",4));
    }
    let patient=format!("{{\"resourceType\":\"Patient\",\"id\":{},\"identifier\":[{{\"system\":\"https://example.invalid/patient-id\",\"value\":{}}}]}}",json(pid),json(pid));
    let mut entries=vec![format!("{{\"fullUrl\":{},\"resource\":{}}}",json(&format!("https://example.invalid/fhir/Patient/{}",pid)),patient)];
    let mut sub_ids=HashSet::new();
    let mut observation_ids=HashSet::new();
    for (i,b) in m.segments[3..].iter().enumerate(){
        fields(b,"OBX",&[1,2,3,4,5,6,11])?;
        let expected=(i+1).to_string();
        if scalar(b,"OBX",1)?!=Some(expected.as_str()){return Err(err("invalid_set_id","OBX",1));}
        let value_type=required(scalar(b,"OBX",2)?,"OBX",2)?;
        let coding=components(b,"OBX",3,3)?;
        let sub=required(scalar(b,"OBX",4)?,"OBX",4)?;
        if !synthetic_id(sub){return Err(err("unsupported_identifier","OBX",4));}
        if !sub_ids.insert(sub){return Err(err("duplicate_observation_id","OBX",4));}
        let value=required(scalar(b,"OBX",5)?,"OBX",5)?;
        let units=components(b,"OBX",6,3)?;
        if scalar(b,"OBX",11)?!=Some("F"){return Err(err("unsupported_result_status","OBX",11));}
        let (code,display,system,value_json)=match value_type{
            "NM"=>{
                if coding!=vec![Some("2345-7"),Some("Glucose"),Some("LN")]{return Err(err("unsupported_observation_code","OBX",3));}
                if units!=vec![Some("mg/dL"),Some("mg/dL"),Some("UCUM")]{return Err(err("unsupported_unit","OBX",6));}
                if !decimal(value){return Err(err("unsupported_numeric_lexeme","OBX",5));}
                ("2345-7","Glucose","http://loinc.org",format!("\"valueQuantity\":{{\"value\":{},\"unit\":\"mg/dL\",\"system\":\"http://unitsofmeasure.org\",\"code\":\"mg/dL\"}}",value))
            },
            "ST"=>{
                if coding!=vec![Some("DEMO-COMMENT"),Some("Demo comment"),Some("L")]{return Err(err("unsupported_observation_code","OBX",3));}
                if units!=vec![None,None,None]{return Err(err("unsupported_unit","OBX",6));}
                if !demo_text(value){return Err(err("unsupported_text_value","OBX",5));}
                ("DEMO-COMMENT","Demo comment","https://example.invalid/lab-code",format!("\"valueString\":{}",json(value)))
            },
            _=>return Err(err("unsupported_value_type","OBX",2)),
        };
        // Negotiated synthetic namespace: exact OBR-3, OBX-3, OBX-4 tuple.
        // Set ID is positional only and never the logical identity.
        let identity=format!("{}|{}|{}",order,code,sub);
        let hash=format!("{:x}",Sha256::digest(identity.as_bytes()));
        let id=format!("DEMO-{}",&hash[..59]);
        if !observation_ids.insert(id.clone()){return Err(err("duplicate_observation_id","OBX",4));}
        let obs=format!("{{\"resourceType\":\"Observation\",\"id\":{},\"identifier\":[{{\"system\":\"https://example.invalid/observation-id\",\"value\":{}}}],\"status\":\"final\",\"code\":{{\"coding\":[{{\"system\":{},\"code\":{},\"display\":{}}}]}},\"subject\":{{\"reference\":{}}},{}}}",
            json(&id),json(&identity),json(system),json(code),json(display),json(&format!("Patient/{}",pid)),value_json);
        entries.push(format!("{{\"fullUrl\":{},\"resource\":{}}}",json(&format!("https://example.invalid/fhir/Observation/{}",id)),obs));
    }
    Ok(format!("{{\"target\":\"4.0.1\",\"mapping\":\"synthetic-oru-r4-v1\",\"transportMetadataNotMapped\":[\"MSH-1..7\",\"MSH-10..12\",\"MSH-18\",\"PID-1\",\"OBR-1\",\"OBR-4\",\"OBX-1\"],\"orderContext\":{{\"fillerId\":{},\"serviceCode\":\"DEMO-LAB\"}},\"bundle\":{{\"resourceType\":\"Bundle\",\"type\":\"collection\",\"entry\":[{}]}}}}",json(order),entries.join(",")))
}
