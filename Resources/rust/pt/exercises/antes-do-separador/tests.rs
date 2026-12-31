use super::*;

/// O trecho antes do separador
#[test]
fn cuts() {
    assert_eq!(before("name=Ana", "="), "name");
    assert_eq!(before("a, b, c", ", "), "a");
}

/// Sem separador, o texto inteiro
#[test]
fn no_separator() {
    assert_eq!(before("sozinho", ";"), "sozinho");
}

/// O separador pode morrer antes do resultado
#[test]
fn temporary_separator() {
    let line = String::from("porta:8080");
    let key: &str;
    {
        let sep = String::from(":");
        key = before(&line, &sep);
    }
    assert_eq!(key, "porta");
}
