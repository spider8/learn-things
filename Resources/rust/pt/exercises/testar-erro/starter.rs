fn check_port(f: fn(&str) -> Result<u16, &'static str>) {
    let _ = f;
}

fn main() {
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
    println!("ok");
}
