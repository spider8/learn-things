fn check_port(f: fn(&str) -> Result<u16, &'static str>) {
    let _ = f;
}

fn main() {
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
    println!("ok");
}
