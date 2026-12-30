use super::*;
use clima::Temperatura;

fn perto(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// Celsius guardado e lido de volta
#[test]
fn celsius() {
    let t = Temperatura::de_celsius(21.5).unwrap();
    assert!(perto(t.celsius(), 21.5));
}

/// A água ferve a 100 °C, ou 212 °F
#[test]
fn para_fahrenheit() {
    assert!(perto(Temperatura::de_celsius(100.0).unwrap().fahrenheit(), 212.0));
    assert!(perto(Temperatura::de_celsius(-40.0).unwrap().fahrenheit(), -40.0));
}

/// 32 °F é 0 °C
#[test]
fn de_fahrenheit() {
    assert!(perto(Temperatura::de_fahrenheit(32.0).unwrap().celsius(), 0.0));
    assert!(perto(Temperatura::de_fahrenheit(98.6).unwrap().celsius(), 37.0));
}

/// Abaixo do zero absoluto não existe
#[test]
fn impossivel() {
    assert!(Temperatura::de_celsius(-300.0).is_none());
    assert!(Temperatura::de_fahrenheit(-500.0).is_none());
}

/// O próprio zero absoluto existe
#[test]
fn zero_absoluto() {
    assert!(Temperatura::de_celsius(-273.15).is_some());
}

/// NaN não é temperatura
#[test]
fn nao_e_numero() {
    assert!(Temperatura::de_celsius(f64::NAN).is_none());
    assert!(Temperatura::de_fahrenheit(f64::NAN).is_none());
}

/// Logo abaixo do zero absoluto já não existe
#[test]
fn logo_abaixo_do_zero() {
    assert!(Temperatura::de_celsius(-273.16).is_none());
}
