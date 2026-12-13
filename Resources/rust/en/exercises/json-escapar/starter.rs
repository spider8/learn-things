struct Record {
    name: String,
    active: bool,
    score: i32,
}

fn escape_string(s: &str) -> String {
    let _ = s;
    String::new()
}

fn to_json(r: &Record) -> String {
    let _ = (&r.name, r.active, r.score);
    String::new()
}

fn main() {
    let r = Record { name: "Ana".into(), active: true, score: 10 };
    println!("{}", to_json(&r));
}
