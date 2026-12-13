use super::*;

/// new guarda largura e altura
#[test]
fn novo() {
    let r = Retangulo::new(3, 4);
    assert_eq!(r.largura, 3);
    assert_eq!(r.altura, 4);
}

/// quadrado tem os lados iguais
#[test]
fn quadrado() {
    assert_eq!(Retangulo::quadrado(5), Retangulo::new(5, 5));
}

/// Área e perímetro de um 3 por 4
#[test]
fn medidas() {
    let r = Retangulo::new(3, 4);
    assert_eq!(r.area(), 12);
    assert_eq!(r.perimetro(), 14);
}

/// Um menor cabe dentro de um maior, e o contrário não
#[test]
fn cabe() {
    let foto = Retangulo::new(10, 15);
    let moldura = Retangulo::new(12, 18);
    assert!(foto.cabe_dentro_de(&moldura));
    assert!(!moldura.cabe_dentro_de(&foto));
}

/// Vale virar o retângulo de lado
#[test]
fn deitado() {
    let porta = Retangulo::new(200, 80);
    let caminhao = Retangulo::new(90, 250);
    assert!(porta.cabe_dentro_de(&caminhao));
}

/// Do mesmo tamanho também cabe
#[test]
fn mesmo_tamanho() {
    let a = Retangulo::quadrado(7);
    assert!(a.cabe_dentro_de(&Retangulo::quadrado(7)));
}
