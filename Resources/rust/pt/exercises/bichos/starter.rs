// Complete as implementações de Animal. O gato se apresenta do jeito dele.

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
        String::new()
    }

    fn som(&self) -> String {
        String::new()
    }
}

impl Animal for Gato {
    fn nome(&self) -> String {
        String::new()
    }

    fn som(&self) -> String {
        String::new()
    }
}

fn main() {
    let rex = Cachorro { nome: String::from("Rex") };
    let mia = Gato { nome: String::from("Mia"), vidas: 7 };
    println!("{}", rex.apresentar());
    println!("{}", mia.apresentar());
}
