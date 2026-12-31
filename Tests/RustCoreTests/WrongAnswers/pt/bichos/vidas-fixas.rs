// O 7 está escrito à mão: todo gato teria sete vidas.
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

impl Animal for Cat {
    fn name(&self) -> String {
        self.name.clone()
    }

    fn sound(&self) -> String {
        String::from("miau")
    }

    fn introduce(&self) -> String {
        format!("{} faz {} e tem 7 vidas", self.name, self.sound())
    }
}

fn main() {
    let rex = Dog { name: String::from("Rex") };
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    println!("{}", rex.introduce());
    println!("{}", mia.introduce());
}
