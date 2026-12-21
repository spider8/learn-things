struct Record {
    name: String,
    active: bool,
    score: i32,
}

fn escape_string(s: &str) -> String {
    let mut out = String::with_capacity(s.len() + 2);
    out.push('"');
    for c in s.chars() {
        match c {
            '"' => out.push_str("\\\""),
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c.is_control() => out.push_str(&format!("\\u{:04x}", c as u32)),
            _ => out.push(c),
        }
    }
    out.push('"');
    out
}

fn to_json(r: &Record) -> String {
    format!(
        "{{\"name\":{},\"active\":{},\"score\":{}}}",
        escape_string(&r.name),
        r.active,
        r.score
    )
}

fn main() {
    let r = Record { name: "Ana".into(), active: true, score: 10 };
    println!("{}", to_json(&r));
}
