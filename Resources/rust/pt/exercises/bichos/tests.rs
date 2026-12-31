use super::*;

/// O cachorro usa a apresentação padrão
#[test]
fn dog() {
    let rex = Dog { name: String::from("Rex") };
    assert_eq!(rex.name(), "Rex");
    assert_eq!(rex.sound(), "au au");
    assert_eq!(rex.introduce(), "Rex faz au au");
    let buddy = Dog { name: String::from("Bidu") };
    assert_eq!(buddy.introduce(), "Bidu faz au au");
}

/// O gato troca a apresentação pela dele
#[test]
fn cat() {
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    assert_eq!(mia.name(), "Mia");
    assert_eq!(mia.sound(), "miau");
    assert_eq!(mia.introduce(), "Mia faz miau e tem 7 vidas");
}

/// Outro gato diz o próprio nome e as próprias vidas
#[test]
fn another_cat() {
    let tom = Cat { name: String::from("Tom"), lives: 9 };
    assert_eq!(tom.introduce(), "Tom faz miau e tem 9 vidas");
}

/// Uma função genérica aceita os dois
#[test]
fn generic() {
    fn sounds(a: &impl Animal, b: &impl Animal) -> String {
        format!("{} e {}", a.sound(), b.sound())
    }
    let rex = Dog { name: String::from("Rex") };
    let tom = Cat { name: String::from("Tom"), lives: 9 };
    assert_eq!(sounds(&rex, &tom), "au au e miau");
}
