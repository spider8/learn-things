fn verificar_porta(f: fn(&str) -> Result<u16, &'static str>) {
    assert_eq!(f("80"), Ok(80));
    assert!(f("").is_err());
    assert!(f("0").is_err());
    assert!(f("65536").is_err());
    assert!(f("abc").is_err());
}

fn main() {
    verificar_porta(|s| {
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
