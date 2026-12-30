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

/// Do mesmo tamanho cabe também fora do quadrado, em pé e de lado
#[test]
fn mesmo_tamanho_em_pe_e_de_lado() {
    let a = Retangulo::new(3, 4);
    assert!(a.cabe_dentro_de(&Retangulo::new(3, 4)));
    assert!(a.cabe_dentro_de(&Retangulo::new(4, 3)));
}

/// Um lado só que cabe não basta
#[test]
fn um_lado_so_nao_basta() {
    assert!(!Retangulo::new(20, 5).cabe_dentro_de(&Retangulo::new(10, 10)));
}
