// Complete as implementações de Animal. O gato se apresenta do jeito dele.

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
        String::new()
    }

    fn sound(&self) -> String {
        String::new()
    }
}

impl Animal for Cat {
    fn name(&self) -> String {
        String::new()
    }

    fn sound(&self) -> String {
        String::new()
    }
}

fn main() {
    let rex = Dog { name: String::from("Rex") };
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    println!("{}", rex.introduce());
    println!("{}", mia.introduce());
}
