// Monta a apresentação do gato aos poucos, com to_string e push_str.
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
        self.name.to_string()
    }

    fn sound(&self) -> String {
        String::from("au au")
    }
}

impl Animal for Cat {
    fn name(&self) -> String {
        self.name.to_string()
    }

    fn sound(&self) -> String {
        String::from("miau")
    }

    fn introduce(&self) -> String {
        let mut text = format!("{} faz {}", self.name(), self.sound());
        text.push_str(&format!(" e tem {} vidas", self.lives));
        text
    }
}

fn main() {
    let rex = Dog {
        name: String::from("Rex"),
    };
    let mia = Cat {
        name: String::from("Mia"),
        lives: 7,
    };
    println!("{}", rex.introduce());
    println!("{}", mia.introduce());
}
