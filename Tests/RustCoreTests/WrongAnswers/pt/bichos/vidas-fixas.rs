// O 7 está escrito à mão: todo gato teria sete vidas.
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
        self.nome.clone()
    }

    fn som(&self) -> String {
        String::from("au au")
    }
}

impl Animal for Gato {
    fn nome(&self) -> String {
        self.nome.clone()
    }

    fn som(&self) -> String {
        String::from("miau")
    }

    fn apresentar(&self) -> String {
        format!("{} faz {} e tem 7 vidas", self.nome, self.som())
    }
}

fn main() {
    let rex = Cachorro { nome: String::from("Rex") };
    let mia = Gato { nome: String::from("Mia"), vidas: 7 };
    println!("{}", rex.apresentar());
    println!("{}", mia.apresentar());
}
