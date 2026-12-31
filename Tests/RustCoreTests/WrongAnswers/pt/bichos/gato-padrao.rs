trait Animal {
    fn name(&self) -> String;
    fn sound(&self) -> String;

    fn introduce(&self) -> String {
        format!("{} faz {}", self.name(), self.sound())
    }
}

struct Dog {
    name: String,
}

struct Cat {
    name: String,
    lives: u8,
}

impl Animal for Dog {
    fn name(&self) -> String {
        self.name.clone()
    }

    fn sound(&self) -> String {
        String::from("au au")
    }
}

// Esqueceu a apresentação própria do gato.
impl Animal for Cat {
    fn name(&self) -> String {
        format!("{} ({} vidas)", self.name, self.lives)
    }

    fn sound(&self) -> String {
        String::from("miau")
    }
}

fn main() {}
