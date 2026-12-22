// As variáveis entram direto no texto do format!.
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
        let Gato { nome, vidas } = self;
        format!("{nome} faz {} e tem {vidas} vidas", self.som())
    }
}

fn main() {
    let rex = Cachorro { nome: String::from("Rex") };
    let mia = Gato { nome: String::from("Mia"), vidas: 7 };
    println!("{}", rex.apresentar());
    println!("{}", mia.apresentar());
}
