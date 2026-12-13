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

// Esqueceu a apresentação própria do gato.
impl Animal for Gato {
    fn nome(&self) -> String {
        format!("{} ({} vidas)", self.nome, self.vidas)
    }

    fn som(&self) -> String {
        String::from("miau")
    }
}

fn main() {}
