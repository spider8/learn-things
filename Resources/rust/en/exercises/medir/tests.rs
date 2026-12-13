use super::*;

/// measure returns the same text and its length
#[test]
fn measure_rustacean() {
    let (text, length) = measure(String::from("rustacean"));
    assert_eq!(text, "rustacean");
    assert_eq!(length, 9);
}

/// An empty string measures zero
#[test]
fn measure_empty() {
    let (text, length) = measure(String::new());
    assert_eq!(text, "");
    assert_eq!(length, 0);
}

/// The longer one can be the second
#[test]
fn second_is_longer() {
    assert_eq!(longer(String::from("sun"), String::from("rain")), "rain");
}

/// The longer one can be the first
#[test]
fn first_is_longer() {
    assert_eq!(longer(String::from("thunder"), String::from("wind")), "thunder");
}

/// On a tie, the first one stays
#[test]
fn tie() {
    assert_eq!(longer(String::from("sea"), String::from("sun")), "sea");
}

/// Counts bytes, not letters: "café" has 5
#[test]
fn bytes_not_letters() {
    assert_eq!(longer(String::from("cake"), String::from("café")), "café");
    assert_eq!(measure(String::from("café")).1, 5);
}
