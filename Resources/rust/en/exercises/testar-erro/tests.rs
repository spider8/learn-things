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
    // Wrong version: accepts port 0.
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
    // Wrong version: answers Err("format") for an empty text.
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
    // Wrong version: answers Err("format") for a number above 65535.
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
    // Wrong version: does not trim the whitespace at the ends.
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
    // Wrong version: answers Err("range") for text that is not a number.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0) | Err(_) => Err("range"),
            Ok(n) => Ok(n),
        }
    });
}

/// Catches refusing 65535, the last valid port
#[test]
#[should_panic]
fn case_7() {
    // Wrong version: answers Err("range") for 65535.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0 | 65535) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}

/// Catches refusing 1, the first valid port
#[test]
#[should_panic]
fn case_8() {
    // Wrong version: answers Err("range") for 1.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("empty"); }
        match s.parse::<u16>() {
            Ok(0 | 1) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}

/// Catches the wrong error for whitespace-only text
#[test]
#[should_panic]
fn case_9() {
    // Wrong version: only a text with no characters at all counts as empty.
    check_port(|s| {
        if s.is_empty() { return Err("empty"); }
        let s = s.trim();
        match s.parse::<u16>() {
            Ok(0) => Err("range"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("range"),
            Err(_) => Err("format"),
        }
    });
}
