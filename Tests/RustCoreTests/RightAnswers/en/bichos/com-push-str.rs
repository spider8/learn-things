// Builds the cat's introduction bit by bit, with to_string and push_str.
trait Animal {
    fn name(&self) -> String;
    fn sound(&self) -> String;

    fn introduce(&self) -> String {
        format!("{} says {}", self.name(), self.sound())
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
        String::from("woof")
    }
}

impl Animal for Cat {
    fn name(&self) -> String {
        self.name.to_string()
    }

    fn sound(&self) -> String {
        String::from("meow")
    }

    fn introduce(&self) -> String {
        let mut text = format!("{} says {}", self.name(), self.sound());
        text.push_str(&format!(" and has {} lives", self.lives));
        text
    }
}

fn main() {
    let rex = Dog { name: String::from("Rex") };
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    println!("{}", rex.introduce());
    println!("{}", mia.introduce());
}
