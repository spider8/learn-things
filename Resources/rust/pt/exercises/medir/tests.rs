use super::*;

/// Medir devolve o mesmo texto e o tamanho dele
#[test]
fn measure_rustacean() {
    let (text, length) = measure(String::from("ferrugem"));
    assert_eq!(text, "ferrugem");
    assert_eq!(length, 8);
}

/// Um texto vazio mede zero
#[test]
fn measure_empty() {
    let (text, length) = measure(String::new());
    assert_eq!(text, "");
    assert_eq!(length, 0);
}

/// O mais longo pode ser o segundo
#[test]
fn second_is_longer() {
    assert_eq!(longer(String::from("sol"), String::from("chuva")), "chuva");
}

/// O mais longo pode ser o primeiro
#[test]
fn first_is_longer() {
    assert_eq!(longer(String::from("trovão"), String::from("vento")), "trovão");
}

/// No empate, fica o primeiro
#[test]
fn tie() {
    assert_eq!(longer(String::from("mar"), String::from("sol")), "mar");
}

/// Conta bytes, não letras: "céu" tem 4
#[test]
fn bytes_not_letters() {
    assert_eq!(longer(String::from("mar"), String::from("céu")), "céu");
    assert_eq!(measure(String::from("céu")).1, 4);
}
