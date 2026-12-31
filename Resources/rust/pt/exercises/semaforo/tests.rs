use super::*;

/// Verde, amarelo, vermelho e de volta ao verde
#[test]
fn cycle() {
    assert_eq!(Light::Green.next(), Light::Yellow);
    assert_eq!(Light::Yellow.next(), Light::Red);
    assert_eq!(Light::Red.next(), Light::Green);
}

/// Quanto tempo cada sinal dura
#[test]
fn durations() {
    assert_eq!(Light::Green.seconds(), 40);
    assert_eq!(Light::Yellow.seconds(), 5);
    assert_eq!(Light::Red.seconds(), 45);
}

/// Um ciclo completo dura 90 segundos
#[test]
fn full_cycle() {
    let mut light = Light::Green;
    let mut total = 0;
    for _ in 0..3 {
        total += light.seconds();
        light = light.next();
    }
    assert_eq!(total, 90);
    assert_eq!(light, Light::Green);
}
