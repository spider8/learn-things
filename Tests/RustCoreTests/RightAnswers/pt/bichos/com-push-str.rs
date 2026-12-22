// Monta a apresentação do gato aos poucos, com to_string e push_str.
trait Animal {
    fn nome(&self) -> String;
    fn som(&self) -> String;

    fn apresentar(&self) -> String {
        format!("{} faz {}", self.nome(), self.som())
    }
}

struct Cachorro {
    nome: String,
}

struct Gato {
    nome: String,
    vidas: u8,
}

impl Animal for Cachorro {
    fn nome(&self) -> String {
        self.nome.to_string()
    }

    fn som(&self) -> String {
        String::from("au au")
    }
}

impl Animal for Gato {
    fn nome(&self) -> String {
        self.nome.to_string()
    }

    fn som(&self) -> String {
        String::from("miau")
    }

    fn apresentar(&self) -> String {
        let mut texto = format!("{} faz {}", self.nome(), self.som());
        texto.push_str(&format!(" e tem {} vidas", self.vidas));
        texto
    }
}

fn main() {
    let rex = Cachorro { nome: String::from("Rex") };
    let mia = Gato { nome: String::from("Mia"), vidas: 7 };
    println!("{}", rex.apresentar());
    println!("{}", mia.apresentar());
}
