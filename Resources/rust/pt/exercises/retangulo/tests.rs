use super::*;

/// new guarda largura e altura
#[test]
fn new() {
    let r = Rectangle::new(3, 4);
    assert_eq!(r.width, 3);
    assert_eq!(r.height, 4);
}

/// square tem os lados iguais
#[test]
fn square() {
    assert_eq!(Rectangle::square(5), Rectangle::new(5, 5));
}

/// Área e perímetro de um 3 por 4
#[test]
fn measurements() {
    let r = Rectangle::new(3, 4);
    assert_eq!(r.area(), 12);
    assert_eq!(r.perimeter(), 14);
}

/// Um menor cabe dentro de um maior, e o contrário não
#[test]
fn fits() {
    let photo = Rectangle::new(10, 15);
    let frame = Rectangle::new(12, 18);
    assert!(photo.fits_inside(&frame));
    assert!(!frame.fits_inside(&photo));
}

/// Vale virar o retângulo de lado
#[test]
fn sideways() {
    let door = Rectangle::new(200, 80);
    let truck = Rectangle::new(90, 250);
    assert!(door.fits_inside(&truck));
}

/// Do mesmo tamanho também cabe
#[test]
fn same_size() {
    let a = Rectangle::square(7);
    assert!(a.fits_inside(&Rectangle::square(7)));
}

/// Do mesmo tamanho cabe também fora do quadrado, em pé e de lado
#[test]
fn same_size_upright_and_sideways() {
    let a = Rectangle::new(3, 4);
    assert!(a.fits_inside(&Rectangle::new(3, 4)));
    assert!(a.fits_inside(&Rectangle::new(4, 3)));
}

/// Um lado só que cabe não basta
#[test]
fn one_side_is_not_enough() {
    assert!(!Rectangle::new(20, 5).fits_inside(&Rectangle::new(10, 10)));
}
