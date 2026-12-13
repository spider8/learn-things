use super::*;

/// O trecho antes do separador
#[test]
fn corta() {
    assert_eq!(antes_de("nome=Ana", "="), "nome");
    assert_eq!(antes_de("a, b, c", ", "), "a");
}

/// Sem separador, o texto inteiro
#[test]
fn sem_separador() {
    assert_eq!(antes_de("sozinho", ";"), "sozinho");
}

/// O separador pode morrer antes do resultado
#[test]
fn separador_temporario() {
    let linha = String::from("porta:8080");
    let chave: &str;
    {
        let sep = String::from(":");
        chave = antes_de(&linha, &sep);
    }
    assert_eq!(chave, "porta");
}
