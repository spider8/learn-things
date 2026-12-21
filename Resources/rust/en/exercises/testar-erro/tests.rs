use super::*;

/// Accepts the correct implementation
#[test]
fn case_1() {
    fn good_port(s: &str) -> Result<u16, &'static str> {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    }
    check_port(good_port);
}

/// Catches accepting port zero
#[test]
#[should_panic]
fn case_2() {
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}

/// Catches wrong error for empty text
#[test]
#[should_panic]
fn case_3() {
    check_port(|s| {
        let s = s.trim();
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}

/// Catches wrong error above 65535
#[test]
#[should_panic]
fn case_4() {
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(_) => Err("format"),
        }
    });
}

/// Catches missing trim
#[test]
#[should_panic]
fn case_5() {
    check_port(|s| {
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}

/// Catches the wrong error for non-numeric text
#[test]
#[should_panic]
fn case_6() {
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) | Err(_) => Err("range"),
            Ok(n) => Ok(n),
        }
    });
}
