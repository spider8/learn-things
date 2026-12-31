use super::*;
use weather::Temperature;

fn close(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// Celsius guardado e lido de volta
#[test]
fn celsius() {
    let t = Temperature::from_celsius(21.5).unwrap();
    assert!(close(t.celsius(), 21.5));
}

/// A água ferve a 100 °C, ou 212 °F
#[test]
fn to_fahrenheit() {
    assert!(close(Temperature::from_celsius(100.0).unwrap().fahrenheit(), 212.0));
    assert!(close(Temperature::from_celsius(-40.0).unwrap().fahrenheit(), -40.0));
}

/// 32 °F é 0 °C
#[test]
fn from_fahrenheit() {
    assert!(close(Temperature::from_fahrenheit(32.0).unwrap().celsius(), 0.0));
    assert!(close(Temperature::from_fahrenheit(98.6).unwrap().celsius(), 37.0));
}

/// Abaixo do zero absoluto não existe
#[test]
fn impossible() {
    assert!(Temperature::from_celsius(-300.0).is_none());
    assert!(Temperature::from_fahrenheit(-500.0).is_none());
}

/// O próprio zero absoluto existe
#[test]
fn absolute_zero() {
    assert!(Temperature::from_celsius(-273.15).is_some());
}

/// NaN não é temperatura
#[test]
fn not_a_number() {
    assert!(Temperature::from_celsius(f64::NAN).is_none());
    assert!(Temperature::from_fahrenheit(f64::NAN).is_none());
}

/// Logo abaixo do zero absoluto já não existe
#[test]
fn just_below_zero() {
    assert!(Temperature::from_celsius(-273.16).is_none());
}
