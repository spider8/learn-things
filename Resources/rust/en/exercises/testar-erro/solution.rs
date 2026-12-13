fn check_port(f: fn(&str) -> Result<u16, &'static str>) {
    assert_eq!(f("80"), Ok(80));
    assert_eq!(f(" 65535 "), Ok(65535));
    assert_eq!(f("1"), Ok(1));
    assert_eq!(f(""), Err("empty"));
    assert_eq!(f("   "), Err("empty"));
    assert_eq!(f("0"), Err("range"));
    assert_eq!(f("65536"), Err("range"));
    assert_eq!(f("abc"), Err("format"));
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
