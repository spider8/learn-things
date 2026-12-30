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
    // Versão errada: aceita a porta 0.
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
    // Versão errada: responde Err("formato") para um texto vazio.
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
    // Versão errada: responde Err("formato") para um número acima de 65535.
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
    // Versão errada: não tira os espaços das pontas.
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
    // Versão errada: responde Err("faixa") para um texto que não é número.
    verificar_porta(|s| {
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
fn caso_7() {
    // Versão errada: responde Err("faixa") para 65535.
    verificar_porta(|s| {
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
fn caso_8() {
    // Versão errada: responde Err("faixa") para 1.
    verificar_porta(|s| {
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
fn caso_9() {
    // Versão errada: só o texto sem nenhum caractere conta como vazio.
    verificar_porta(|s| {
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
