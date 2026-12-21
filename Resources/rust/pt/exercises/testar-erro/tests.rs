use super::*;

/// Aceita a implementação correta
#[test]
fn caso_1() {
    fn porta_certa(s: &str) -> Result<u16, &'static str> {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    }
    verificar_porta(porta_certa);
}

/// Detecta porta zero aceita
#[test]
#[should_panic]
fn caso_2() {
    verificar_porta(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta erro errado para texto vazio
#[test]
#[should_panic]
fn caso_3() {
    verificar_porta(|s| {
        let s = s.trim();
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta erro errado acima de 65535
#[test]
#[should_panic]
fn caso_4() {
    verificar_porta(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta falta de trim
#[test]
#[should_panic]
fn caso_5() {
    verificar_porta(|s| {
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta erro errado para texto que não é número
#[test]
#[should_panic]
fn caso_6() {
    verificar_porta(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) | Err(_) => Err("faixa"),
            Ok(n) => Ok(n),
        }
    });
}
