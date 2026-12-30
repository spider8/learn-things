use super::*;
use weather::Temperature;

fn close(a: f64, b: f64) -> bool {
    (a - b).abs() < 1e-9
}

/// Celsius stored and read back
#[test]
fn celsius() {
    let t = Temperature::from_celsius(21.5).unwrap();
    assert!(close(t.celsius(), 21.5));
}

/// Water boils at 100 °C, or 212 °F
#[test]
fn to_fahrenheit() {
    assert!(close(Temperature::from_celsius(100.0).unwrap().fahrenheit(), 212.0));
    assert!(close(Temperature::from_celsius(-40.0).unwrap().fahrenheit(), -40.0));
}

/// 32 °F is 0 °C
#[test]
fn from_fahrenheit() {
    assert!(close(Temperature::from_fahrenheit(32.0).unwrap().celsius(), 0.0));
    assert!(close(Temperature::from_fahrenheit(98.6).unwrap().celsius(), 37.0));
}

/// Below absolute zero does not exist
#[test]
fn impossible() {
    assert!(Temperature::from_celsius(-300.0).is_none());
    assert!(Temperature::from_fahrenheit(-500.0).is_none());
}

/// Absolute zero itself exists
#[test]
fn absolute_zero() {
    assert!(Temperature::from_celsius(-273.15).is_some());
}

/// NaN is not a temperature
#[test]
fn not_a_number() {
    assert!(Temperature::from_celsius(f64::NAN).is_none());
    assert!(Temperature::from_fahrenheit(f64::NAN).is_none());
}

/// Just below absolute zero is already too cold
#[test]
fn just_below_zero() {
    assert!(Temperature::from_celsius(-273.16).is_none());
}
