fn verificar_porta(f: fn(&str) -> Result<u16, &'static str>) {
    assert_eq!(f("80"), Ok(80));
    assert_eq!(f(" 65535 "), Ok(65535));
    assert_eq!(f("1"), Ok(1));
    assert_eq!(f(""), Err("vazio"));
    assert_eq!(f("   "), Err("vazio"));
    assert_eq!(f("0"), Err("faixa"));
    assert_eq!(f("65536"), Err("faixa"));
    assert_eq!(f("abc"), Err("formato"));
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
