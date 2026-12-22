use super::*;

/// O cachorro usa a apresentação padrão
#[test]
fn cachorro() {
    let rex = Cachorro { nome: String::from("Rex") };
    assert_eq!(rex.nome(), "Rex");
    assert_eq!(rex.som(), "au au");
    assert_eq!(rex.apresentar(), "Rex faz au au");
    let bidu = Cachorro { nome: String::from("Bidu") };
    assert_eq!(bidu.apresentar(), "Bidu faz au au");
}

/// O gato troca a apresentação pela dele
#[test]
fn gato() {
    let mia = Gato { nome: String::from("Mia"), vidas: 7 };
    assert_eq!(mia.nome(), "Mia");
    assert_eq!(mia.som(), "miau");
    assert_eq!(mia.apresentar(), "Mia faz miau e tem 7 vidas");
}

/// Outro gato diz o próprio nome e as próprias vidas
#[test]
fn outro_gato() {
    let tom = Gato { nome: String::from("Tom"), vidas: 9 };
    assert_eq!(tom.apresentar(), "Tom faz miau e tem 9 vidas");
}

/// Uma função genérica aceita os dois
#[test]
fn generico() {
    fn sons(a: &impl Animal, b: &impl Animal) -> String {
        format!("{} e {}", a.som(), b.som())
    }
    let rex = Cachorro { nome: String::from("Rex") };
    let tom = Gato { nome: String::from("Tom"), vidas: 9 };
    assert_eq!(sons(&rex, &tom), "au au e miau");
}
