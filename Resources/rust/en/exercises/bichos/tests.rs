use super::*;

/// The dog uses the default introduction
#[test]
fn dog() {
    let rex = Dog { name: String::from("Rex") };
    assert_eq!(rex.name(), "Rex");
    assert_eq!(rex.sound(), "woof");
    assert_eq!(rex.introduce(), "Rex says woof");
    let buddy = Dog { name: String::from("Buddy") };
    assert_eq!(buddy.introduce(), "Buddy says woof");
}

/// The cat replaces the introduction with its own
#[test]
fn cat() {
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    assert_eq!(mia.name(), "Mia");
    assert_eq!(mia.sound(), "meow");
    assert_eq!(mia.introduce(), "Mia says meow and has 7 lives");
}

/// Another cat gives its own name and its own lives
#[test]
fn another_cat() {
    let tom = Cat { name: String::from("Tom"), lives: 9 };
    assert_eq!(tom.introduce(), "Tom says meow and has 9 lives");
}

/// A generic function accepts both
#[test]
fn generic() {
    fn sounds(a: &impl Animal, b: &impl Animal) -> String {
        format!("{} and {}", a.sound(), b.sound())
    }
    let rex = Dog { name: String::from("Rex") };
    let tom = Cat { name: String::from("Tom"), lives: 9 };
    assert_eq!(sounds(&rex, &tom), "woof and meow");
}
