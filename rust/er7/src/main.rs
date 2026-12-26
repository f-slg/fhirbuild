mod adt;
mod oru;
use std::io::{self, Read, Write};
use fhirbuild_er7::{Limits, parse_er7};
use sha2::{Digest,Sha256};

const INPUT_MAGIC: &[u8] = b"FBADT-BATCH-V1\n";
const OUTPUT_MAGIC: &[u8] = b"FBADT-RESULT-V1\n";
const MAX_MESSAGES: usize = 1_000;
const MAX_BATCH_INPUT: usize = 16 * 1024 * 1024;
const MAX_MESSAGE_OUTPUT: usize = 4 * 1024 * 1024;
const MAX_BATCH_OUTPUT: usize = 32 * 1024 * 1024;

// The single-message CLI and framed batch use this exact conversion and error
// serializer. Batch payload bytes are identical to one CLI invocation.
fn convert_for(input: &[u8], limits: Limits, mapper: fn(&fhirbuild_er7::Message)->Result<String,adt::MappingError>) -> Result<String, String> {
    let msg = match parse_er7(input, limits) {
        Ok(m) => m,
        Err(e) => {
            let segment = e.segment.map(|n| n.to_string()).unwrap_or("null".into());
            let field = e.field.map(|n| n.to_string()).unwrap_or("null".into());
            return Err(format!("{{\"error\":\"{:?}\",\"segmentIndex\":{},\"field\":{}}}\n",
                e.code, segment, field));
        }
    };
    match mapper(&msg) {
        Ok(result) => Ok(format!("{{\"input_sha256\":\"{:x}\",{}\n",
            Sha256::digest(input), &result[1..])),
        Err(e) => Err(format!("{{\"error\":\"{}\",\"segment\":\"{}\",\"field\":{}}}\n",
            e.code,e.segment,e.field)),
    }
}

fn convert(input: &[u8], limits: Limits) -> Result<String,String> {
    convert_for(input,limits,adt::adt_r4)
}
fn convert_oru(input: &[u8], mut limits: Limits) -> Result<String,String> {
    limits.max_bytes=65_536;
    limits.max_segments=19;
    // ORU example explicitly negotiates CR-only ASCII ER7 and one message.
    if input.len()>limits.max_bytes {
        return Err("{\"error\":\"MessageTooLarge\",\"segmentIndex\":null,\"field\":null}\n".into());
    }
    if !input.ends_with(b"\r") || input.contains(&b'\n') || !input.is_ascii() {
        return Err("{\"error\":\"unsupported_transport\",\"segment\":\"message\",\"field\":0}\n".into());
    }
    convert_for(input,limits,oru::oru_r4)
}

fn read_u32(input: &mut impl Read) -> Result<usize, &'static str> {
    let mut word = [0u8;4];
    input.read_exact(&mut word).map_err(|_| "batch_invalid_frame")?;
    Ok(u32::from_be_bytes(word) as usize)
}

// Application-specific length-prefix transport, not MLLP or ER7 delimiter
// inference. Buffer bounded output until all input boundaries and EOF pass.
// No partially valid frame stream is returned after a malformed input batch.
fn batch(input: &mut impl Read, limits: Limits) -> Result<Vec<u8>, &'static str> {
    let mut magic = [0u8; INPUT_MAGIC.len()];
    input.read_exact(&mut magic).map_err(|_| "batch_invalid_frame")?;
    if magic.as_slice() != INPUT_MAGIC { return Err("batch_invalid_frame"); }
    let count = read_u32(input)?;
    if count == 0 || count > MAX_MESSAGES { return Err("batch_count_limit"); }
    let mut total_in = 0usize;
    let mut output = Vec::new();
    output.extend_from_slice(OUTPUT_MAGIC);
    output.extend_from_slice(&(count as u32).to_be_bytes());
    for _ in 0..count {
        let len = read_u32(input)?;
        if len == 0 || len > limits.max_bytes { return Err("batch_message_limit"); }
        total_in = total_in.checked_add(len).ok_or("batch_input_limit")?;
        if total_in > MAX_BATCH_INPUT { return Err("batch_input_limit"); }
        let mut msg = vec![0u8;len];
        input.read_exact(&mut msg).map_err(|_| "batch_invalid_frame")?;
        let digest = Sha256::digest(&msg);
        let (status,payload) = match convert(&msg,limits) {
            Ok(json) => (0u8,json),
            Err(json) => (1u8,json),
        };
        if payload.is_empty() || payload.len() > MAX_MESSAGE_OUTPUT {
            return Err("batch_message_output_limit");
        }
        let next_len = output.len().checked_add(1+32+4+payload.len()).ok_or("batch_output_limit")?;
        if next_len > MAX_BATCH_OUTPUT { return Err("batch_output_limit"); }
        output.push(status);
        output.extend_from_slice(&digest);
        output.extend_from_slice(&(payload.len() as u32).to_be_bytes());
        output.extend_from_slice(payload.as_bytes());
    }
    let mut trailing = [0u8;1];
    if input.read(&mut trailing).map_err(|_| "batch_invalid_frame")? != 0 {
        return Err("batch_invalid_frame");
    }
    Ok(output)
}

fn main() {
    let limits = Limits::default();
    let args: Vec<_> = std::env::args_os().skip(1).collect();
    if args.len() == 1 && args[0].as_os_str() == std::ffi::OsStr::new("--batch-v1") {
        let mut input = io::stdin().lock();
        match batch(&mut input, limits) {
            Ok(frame) => {
                if io::stdout().lock().write_all(&frame).is_err() {
                    eprintln!("{{\"error\":\"batch_output_io\"}}");
                    std::process::exit(2);
                }
            }
            Err(code) => {
                eprintln!("{{\"error\":\"{}\"}}", code);
                std::process::exit(2);
            }
        }
        return;
    }
    let oru_mode=args.len()==1 && args[0].as_os_str()==std::ffi::OsStr::new("--oru-r4-v1");
    if !args.is_empty() && !oru_mode {
        eprintln!("{{\"error\":\"unsupported_mode\"}}");
        std::process::exit(2);
    }
    let mut input = Vec::new();
    let limit=if oru_mode {65_536} else {limits.max_bytes};
    if io::stdin().lock().take(limit as u64+1).read_to_end(&mut input).is_err() {
        eprintln!("{{\"error\":\"input_io\"}}");
        std::process::exit(2);
    }
    match if oru_mode {convert_oru(&input,limits)} else {convert(&input,limits)} {
        Ok(result) => print!("{}",result),
        Err(e) => {
            eprint!("{}",e);
            std::process::exit(2);
        }
    }
}
