//! Experimental bounded ER7 parser. It does not infer clinical semantics or
//! construct FHIR resources. The parser is deliberately dependency-free.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Limits {
    pub max_bytes: usize,
    pub max_segments: usize,
    pub max_fields: usize,
    pub max_repetitions: usize,
    pub max_components: usize,
    pub max_subcomponents: usize,
}

impl Default for Limits {
    fn default() -> Self {
        Self {
            max_bytes: 1024 * 1024,
            max_segments: 512,
            max_fields: 128,
            max_repetitions: 64,
            max_components: 64,
            max_subcomponents: 64,
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ErrorCode {
    InvalidLimits,
    MessageTooLarge,
    InvalidFrame,
    MissingMsh,
    InvalidDelimiters,
    InvalidSegment,
    TooManySegments,
    TooManyFields,
    TooManyRepetitions,
    TooManyComponents,
    TooManySubcomponents,
    UnterminatedEscape,
    UnsupportedEscape,
    UnsupportedCharset,
    InvalidControlCharacter,
    MissingMessageType,
    MissingVersion,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ParseError {
    pub code: ErrorCode,
    /// Zero-based segment index; absent for message-level errors.
    pub segment: Option<usize>,
    /// One-based HL7 field number. No payload is included.
    pub field: Option<usize>,
}

fn error(code: ErrorCode, segment: Option<usize>, field: Option<usize>) -> ParseError {
    ParseError { code, segment, field }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Delimiters {
    pub field: char,
    pub component: char,
    pub repetition: char,
    pub escape: char,
    pub subcomponent: char,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Atom {
    Empty,
    /// Explicit null lexeme (two quotes), not an omitted field.
    Null,
    Text { raw: String, decoded: String },
}

impl Atom {
    pub fn text(&self) -> Option<&str> {
        match self {
            Self::Text { decoded, .. } => Some(decoded.as_str()),
            _ => None,
        }
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Component {
    pub subcomponents: Vec<Atom>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Repetition {
    pub components: Vec<Component>,
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Field {
    pub raw: String,
    pub repetitions: Vec<Repetition>,
}

impl Field {
    /// Returns only a single, scalar subcomponent in the first repetition.
    /// This is suitable for the metadata fields inspected by this parser.
    pub fn component_text(&self, one_based: usize) -> Option<&str> {
        let part = self.repetitions.first()?.components.get(one_based.checked_sub(1)?)?;
        if part.subcomponents.len() != 1 { return None; }
        part.subcomponents.first()?.text()
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Segment {
    pub name: String,
    pub fields: Vec<Field>,
}

impl Segment {
    /// HL7 fields are one-based; MSH-1 is retained explicitly.
    pub fn field(&self, number: usize) -> Option<&Field> {
        self.fields.get(number.checked_sub(1)?)
    }
}

#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Message {
    pub delimiters: Delimiters,
    pub segments: Vec<Segment>,
    pub version: String,
    pub message_type: String,
    pub trigger: String,
    pub charset: String,
}

fn check_limits(l: Limits) -> Result<(), ParseError> {
    if l.max_bytes == 0 || l.max_segments == 0 || l.max_fields < 2
        || l.max_repetitions == 0 || l.max_components == 0 || l.max_subcomponents == 0
    {
        return Err(error(ErrorCode::InvalidLimits, None, None));
    }
    Ok(())
}

fn split_bounded<'a>(
    text: &'a str,
    separator: char,
    escape: char,
    max_parts: usize,
    too_many: ErrorCode,
    segment: usize,
    field: Option<usize>,
) -> Result<Vec<&'a str>, ParseError> {
    let mut out = Vec::new();
    let mut escaping = false;
    let mut start = 0;
    for (index, ch) in text.char_indices() {
        if ch == escape {
            escaping = !escaping;
        } else if ch == separator && !escaping {
            if out.len() >= max_parts {
                return Err(error(too_many, Some(segment), field));
            }
            out.push(&text[start..index]);
            start = index + ch.len_utf8();
        }
    }
    if escaping {
        return Err(error(ErrorCode::UnterminatedEscape, Some(segment), field));
    }
    if out.len() >= max_parts {
        return Err(error(too_many, Some(segment), field));
    }
    out.push(&text[start..]);
    Ok(out)
}

fn decode_atom(raw: &str, d: Delimiters, seg: usize, field: usize) -> Result<Atom, ParseError> {
    if raw.is_empty() { return Ok(Atom::Empty); }
    if raw == "\"\"" { return Ok(Atom::Null); }
    let mut decoded = String::with_capacity(raw.len());
    let mut chars = raw.chars();
    while let Some(ch) = chars.next() {
        if ch != d.escape { decoded.push(ch); continue; }
        // Initial scope: F, S, R, T, E are the five literal separator escapes.
        // Formatting, hexadecimal, local, charset, and unknown escapes fail closed.
        let code = chars.next().ok_or_else(|| error(ErrorCode::UnterminatedEscape, Some(seg), Some(field)))?;
        if chars.next() != Some(d.escape) {
            return Err(error(ErrorCode::UnsupportedEscape, Some(seg), Some(field)));
        }
        decoded.push(match code {
            'F' => d.field,
            'S' => d.component,
            'R' => d.repetition,
            'T' => d.subcomponent,
            'E' => d.escape,
            _ => return Err(error(ErrorCode::UnsupportedEscape, Some(seg), Some(field))),
        });
    }
    Ok(Atom::Text { raw: raw.into(), decoded })
}

fn parse_field(raw: &str, d: Delimiters, l: Limits, seg: usize, field: usize) -> Result<Field, ParseError> {
    let mut repetitions = Vec::new();
    for repeat in split_bounded(raw, d.repetition, d.escape, l.max_repetitions,
                                ErrorCode::TooManyRepetitions, seg, Some(field))? {
        let mut components = Vec::new();
        for component in split_bounded(repeat, d.component, d.escape, l.max_components,
                                       ErrorCode::TooManyComponents, seg, Some(field))? {
            let subcomponents = split_bounded(component, d.subcomponent, d.escape,
                l.max_subcomponents, ErrorCode::TooManySubcomponents, seg, Some(field))?
                .into_iter()
                .map(|atom| decode_atom(atom, d, seg, field))
                .collect::<Result<Vec<_>, _>>()?;
            components.push(Component { subcomponents });
        }
        repetitions.push(Repetition { components });
    }
    Ok(Field { raw: raw.into(), repetitions })
}

// MSH-1 and MSH-2 declare delimiters and are not interpreted as ER7 payload.
fn raw_header_field(text: &str) -> Field {
    Field {
        raw: text.into(),
        repetitions: vec![Repetition { components: vec![Component {
            subcomponents: vec![Atom::Text { raw: text.into(), decoded: text.into() }],
        }] }],
    }
}

fn read_delimiters(header: &str) -> Result<Delimiters, ParseError> {
    let b = header.as_bytes();
    if !b.starts_with(b"MSH") {
        return Err(error(ErrorCode::MissingMsh, Some(0), None));
    }
    if b.len() < 9 || b[8] != b[3] {
        return Err(error(ErrorCode::InvalidDelimiters, Some(0), Some(2)));
    }
    // First prototype accepts four distinct printable ASCII punctuation
    // encoding characters; truncation (the optional fifth) is unsupported.
    let ds = &b[3..8];
    if ds.iter().any(|x| !(0x21..=0x7e).contains(x) || x.is_ascii_alphanumeric()
                    || *x == b'"') ||
        ds.iter().enumerate().any(|(i,x)| ds[..i].contains(x))
    {
        return Err(error(ErrorCode::InvalidDelimiters, Some(0), Some(2)));
    }
    Ok(Delimiters {
        field: ds[0] as char, component: ds[1] as char,
        repetition: ds[2] as char, escape: ds[3] as char,
        subcomponent: ds[4] as char,
    })
}

/// Parse one bounded UTF-8/ASCII ER7 message. CR and CRLF segment terminators
/// are accepted; empty interior segments, LF-only and embedded control
/// characters fail. This does not validate clinical profiles or MSH events.
pub fn parse_er7(bytes: &[u8], limits: Limits) -> Result<Message, ParseError> {
    check_limits(limits)?;
    if bytes.len() > limits.max_bytes {
        return Err(error(ErrorCode::MessageTooLarge, None, None));
    }
    let text = std::str::from_utf8(bytes)
        .map_err(|_| error(ErrorCode::UnsupportedCharset, None, None))?;
    let mut rows = text.split('\r').peekable();
    let mut segments = Vec::new();
    let mut delimiters = None;
    while let Some(mut line) = rows.next() {
        if !segments.is_empty() {
            line = line.strip_prefix('\n').unwrap_or(line);
        }
        if line.is_empty() && rows.peek().is_none() { break; }
        let i = segments.len();
        if i >= limits.max_segments {
            return Err(error(ErrorCode::TooManySegments, None, None));
        }
        if line.chars().any(char::is_control) {
            return Err(error(ErrorCode::InvalidControlCharacter, Some(i), None));
        }
        let d = if let Some(current) = delimiters { current } else {
            let current = read_delimiters(line)?;
            delimiters = Some(current);
            current
        };
        let b = line.as_bytes();
        if b.len() < 3 || !b[..3].iter().all(|x| x.is_ascii_uppercase() || x.is_ascii_digit())
            || b.len() > 3 && b[3] != d.field as u8
        {
            return Err(error(ErrorCode::InvalidSegment, Some(i), None));
        }
        let name = &line[..3];
        if i > 0 && name == "MSH" {
            return Err(error(ErrorCode::InvalidSegment, Some(i), None));
        }
        let mut fields = Vec::new();
        let (start, capacity, first_field) = if i == 0 {
            fields.push(raw_header_field(&line[3..4]));
            fields.push(raw_header_field(&line[4..8]));
            (9, limits.max_fields - 2, 3)
        } else if line.len() > 3 {
            (4, limits.max_fields, 1)
        } else {
            segments.push(Segment { name: name.into(), fields });
            continue;
        };
        for (offset, raw) in split_bounded(&line[start..], d.field, d.escape, capacity,
                                           ErrorCode::TooManyFields, i, None)?.into_iter().enumerate() {
            fields.push(parse_field(raw, d, limits, i, first_field + offset)?);
        }
        segments.push(Segment { name: name.into(), fields });
    }
    let msh = segments.first().ok_or_else(|| error(ErrorCode::MissingMsh, None, None))?;
    let message_type = msh.field(9).and_then(|f| f.component_text(1))
        .filter(|s| !s.is_empty()).ok_or_else(|| error(ErrorCode::MissingMessageType, Some(0), Some(9)))?.to_string();
    let trigger = msh.field(9).and_then(|f| f.component_text(2))
        .filter(|s| !s.is_empty()).ok_or_else(|| error(ErrorCode::MissingMessageType, Some(0), Some(9)))?.to_string();
    let version = msh.field(12).and_then(|f| f.component_text(1))
        .filter(|s| !s.is_empty()).ok_or_else(|| error(ErrorCode::MissingVersion, Some(0), Some(12)))?.to_string();
    let charset = match msh.field(18) {
        None => "ASCII",
        Some(field) if field.raw.is_empty() => "ASCII",
        Some(field) if field.raw == "ASCII" => "ASCII",
        Some(field) if field.raw == "UNICODE UTF-8" => "UNICODE UTF-8",
        _ => return Err(error(ErrorCode::UnsupportedCharset, Some(0), Some(18))),
    }.to_string();
    if charset == "ASCII" && !bytes.is_ascii() {
        return Err(error(ErrorCode::UnsupportedCharset, Some(0), Some(18)));
    }
    let delimiters = delimiters.ok_or_else(|| error(ErrorCode::MissingMsh, None, None))?;
    Ok(Message { delimiters, segments, version, message_type, trigger, charset })
}

/// Validate exactly one complete MLLP frame (VT, payload, FS+CR). No sockets,
/// incremental buffering or ACK generation. Those belong to another layer.
pub fn parse_mllp(frame: &[u8], limits: Limits) -> Result<Message, ParseError> {
    check_limits(limits)?;
    if frame.len() > limits.max_bytes.saturating_add(3) {
        return Err(error(ErrorCode::MessageTooLarge, None, None));
    }
    if frame.len() < 3 || frame[0] != 0x0b || !frame.ends_with(&[0x1c, 0x0d]) {
        return Err(error(ErrorCode::InvalidFrame, None, None));
    }
    let payload = &frame[1..frame.len() - 2];
    if payload.iter().any(|b| *b == 0x0b || *b == 0x1c) {
        return Err(error(ErrorCode::InvalidFrame, None, None));
    }
    parse_er7(payload, limits)
}
