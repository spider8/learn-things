// The variables go straight into the format! text.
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
        self.name.clone()
    }

    fn sound(&self) -> String {
        String::from("woof")
    }
}

impl Animal for Cat {
    fn name(&self) -> String {
        self.name.clone()
    }

    fn sound(&self) -> String {
        String::from("meow")
    }

    fn introduce(&self) -> String {
        let Cat { name, lives } = self;
        format!("{name} says {} and has {lives} lives", self.sound())
    }
}

fn main() {
    let rex = Dog { name: String::from("Rex") };
    let mia = Cat { name: String::from("Mia"), lives: 7 };
    println!("{}", rex.introduce());
    println!("{}", mia.introduce());
}
