use super::*;

/// Aceita a implementação correta
#[test]
fn case_1() {
    fn good_port(s: &str) -> Result<u16, &'static str> {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    }
    check_port(good_port);
}

/// Detecta porta zero aceita
#[test]
#[should_panic]
fn case_2() {
    // Versão errada: aceita a porta 0.
    check_port(|s| {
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
fn case_3() {
    // Versão errada: responde Err("formato") para um texto vazio.
    check_port(|s| {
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
fn case_4() {
    // Versão errada: responde Err("formato") para um número acima de 65535.
    check_port(|s| {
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
fn case_5() {
    // Versão errada: não tira os espaços das pontas.
    check_port(|s| {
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
fn case_6() {
    // Versão errada: responde Err("faixa") para um texto que não é número.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0) | Err(_) => Err("faixa"),
            Ok(n) => Ok(n),
        }
    });
}

/// Detecta 65535, a última porta válida, recusada
#[test]
#[should_panic]
fn case_7() {
    // Versão errada: responde Err("faixa") para 65535.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0 | 65535) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta 1, a primeira porta válida, recusada
#[test]
#[should_panic]
fn case_8() {
    // Versão errada: responde Err("faixa") para 1.
    check_port(|s| {
        let s = s.trim();
        if s.is_empty() { return Err("vazio"); }
        match s.parse::<u16>() {
            Ok(0 | 1) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}

/// Detecta erro errado para texto só com espaços
#[test]
#[should_panic]
fn case_9() {
    // Versão errada: só o texto sem nenhum caractere conta como vazio.
    check_port(|s| {
        if s.is_empty() { return Err("vazio"); }
        let s = s.trim();
        match s.parse::<u16>() {
            Ok(0) => Err("faixa"),
            Ok(n) => Ok(n),
            Err(e) if *e.kind() == std::num::IntErrorKind::PosOverflow => Err("faixa"),
            Err(_) => Err("formato"),
        }
    });
}
