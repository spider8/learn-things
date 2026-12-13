struct Record { name: String, active: bool, score: i32 }
fn escape_string(s: &str) -> String { format!("\"{s}\"") }
fn to_json(r: &Record) -> String {
    format!("{{\"name\":{},\"active\":{},\"score\":{}}}", escape_string(&r.name), r.active, r.score)
}
