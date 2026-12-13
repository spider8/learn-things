use super::*;

/// Medir devolve o mesmo texto e o tamanho dele
#[test]
fn medir_ferrugem() {
    let (texto, tamanho) = medir(String::from("ferrugem"));
    assert_eq!(texto, "ferrugem");
    assert_eq!(tamanho, 8);
}

/// Um texto vazio mede zero
#[test]
fn medir_vazio() {
    let (texto, tamanho) = medir(String::new());
    assert_eq!(texto, "");
    assert_eq!(tamanho, 0);
}

/// O mais longo pode ser o segundo
#[test]
fn segundo_mais_longo() {
    assert_eq!(mais_longo(String::from("sol"), String::from("chuva")), "chuva");
}

/// O mais longo pode ser o primeiro
#[test]
fn primeiro_mais_longo() {
    assert_eq!(mais_longo(String::from("trovão"), String::from("vento")), "trovão");
}

/// No empate, fica o primeiro
#[test]
fn empate() {
    assert_eq!(mais_longo(String::from("mar"), String::from("sol")), "mar");
}

/// Conta bytes, não letras: "céu" tem 4
#[test]
fn bytes_nao_letras() {
    assert_eq!(mais_longo(String::from("mar"), String::from("céu")), "céu");
    assert_eq!(medir(String::from("céu")).1, 4);
}
