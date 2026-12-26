use fhirbuild_er7::{parse_er7, parse_mllp, Atom, ErrorCode, Limits};
const ADT: &str = concat!(
    "MSH|^~\\&|DEMO|SYNTH|DEMO|SYNTH|20261226||ADT^A01^ADT_A01|DEMO-1|P|2.5.1\r",
    "PID|1||DEMO-P^^^TEST^MR~DEMO-ALT^^^TEST^PI||Fiction\\F\\Name^Example||\"\"|U\r",
    "PV1|1|I\r"
);
const ORU: &str = concat!(
    "MSH|^~\\&|DEMO|SYNTH|DEMO|SYNTH|20261226||ORU^R01^ORU_R01|DEMO-2|P|2.5.1\r",
    "PID|1||DEMO-P^^^TEST^MR\r",
    "OBR|1|||29463-7^Body weight^LN\r",
    "OBX|1|NM|29463-7^Body weight^LN||72.00|kg^kg^UCUM|||||F\r"
);

#[test]
fn synthetic_adt_preserves_delimiters_repetitions_null_and_escapes() {
    let message = parse_er7(ADT.as_bytes(), Limits::default()).unwrap();
    assert_eq!(message.version, "2.5.1");
    assert_eq!((&*message.message_type, &*message.trigger), ("ADT", "A01"));
    assert_eq!(message.segments[0].field(1).unwrap().raw, "|");
    assert_eq!(message.segments[0].field(2).unwrap().raw, "^~\\&");
    let pid = &message.segments[1];
    assert_eq!(pid.field(3).unwrap().repetitions.len(), 2);
    assert_eq!(pid.field(5).unwrap().component_text(1), Some("Fiction|Name"));
    assert_eq!(pid.field(7).unwrap().repetitions[0].components[0].subcomponents[0], Atom::Null);
    assert_eq!(pid.field(2).unwrap().repetitions[0].components[0].subcomponents[0], Atom::Empty);
    assert!(pid.field(9).is_none());
}

#[test]
fn synthetic_oru_preserves_decimal_and_coding_lexemes() {
    let message = parse_er7(ORU.as_bytes(), Limits::default()).unwrap();
    assert_eq!((&*message.message_type, &*message.trigger), ("ORU", "R01"));
    let obx = &message.segments[3];
    assert_eq!(obx.field(3).unwrap().component_text(3), Some("LN"));
    assert_eq!(obx.field(5).unwrap().component_text(1), Some("72.00"));
    assert_eq!(obx.field(6).unwrap().component_text(3), Some("UCUM"));
}

#[test]
fn recognizes_nonstandard_delimiters_and_one_mllp_frame() {
    let custom = "MSH*!%?+*A*B*C*D*20260101**ADT!A01*DEMO*P*2.5.1\rPID*1**X!Y%Z**one?F?two\r";
    let parsed = parse_er7(custom.as_bytes(), Limits::default()).unwrap();
    assert_eq!(parsed.delimiters.field, '*');
    assert_eq!(parsed.segments[1].field(3).unwrap().repetitions.len(), 2);
    assert_eq!(parsed.segments[1].field(5).unwrap().component_text(1), Some("one*two"));
    let mut frame = vec![0x0b];
    frame.extend_from_slice(ORU.as_bytes());
    frame.extend_from_slice(&[0x1c, 0x0d]);
    assert_eq!(parse_mllp(&frame, Limits::default()).unwrap(),
               parse_er7(ORU.as_bytes(), Limits::default()).unwrap());
    frame.pop();
    assert_eq!(parse_mllp(&frame, Limits::default()).unwrap_err().code, ErrorCode::InvalidFrame);
}

#[test]
fn rejects_unknown_escapes_malformed_headers_and_missing_version() {
    let bad = ADT.replace("\\F\\", "\\Z\\");
    assert_eq!(parse_er7(bad.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::UnsupportedEscape);
    let bad = ADT.replace("\\F\\", "\\F");
    assert_eq!(parse_er7(bad.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::UnterminatedEscape);
    let bad = ADT.replace("2.5.1", "");
    assert_eq!(parse_er7(bad.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::MissingVersion);
    let bad = ADT.replace("^~\\&", "^^\\&");
    assert_eq!(parse_er7(bad.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::InvalidDelimiters);
    let bad = ADT.replace('\r', "\n");
    assert_eq!(parse_er7(bad.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::InvalidControlCharacter);
    let crlf = ADT.replace('\r', "\r\n");
    assert_eq!(parse_er7(crlf.as_bytes(), Limits::default()).unwrap(),
               parse_er7(ADT.as_bytes(), Limits::default()).unwrap());
}

#[test]
fn enforces_scope_limits_and_declared_charset() {
    let mut l = Limits::default();
    l.max_bytes = 100;
    assert_eq!(parse_er7(ADT.as_bytes(), l).unwrap_err().code, ErrorCode::MessageTooLarge);
    l = Limits::default(); l.max_segments = 2;
    assert_eq!(parse_er7(ADT.as_bytes(), l).unwrap_err().code, ErrorCode::TooManySegments);
    l = Limits::default(); l.max_repetitions = 1;
    assert_eq!(parse_er7(ADT.as_bytes(), l).unwrap_err().code, ErrorCode::TooManyRepetitions);
    let unicode = ADT.replace("Example", "Ejémplo");
    assert_eq!(parse_er7(unicode.as_bytes(), Limits::default()).unwrap_err().code, ErrorCode::UnsupportedCharset);
    let utf8 = unicode.replace("2.5.1\r", "2.5.1||||||UNICODE UTF-8\r");
    assert_eq!(parse_er7(utf8.as_bytes(), Limits::default()).unwrap().charset, "UNICODE UTF-8");
}
