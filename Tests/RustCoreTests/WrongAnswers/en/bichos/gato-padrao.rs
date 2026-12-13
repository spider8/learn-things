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

// Forgot the cat's own introduction.
impl Animal for Cat {
    fn name(&self) -> String {
        format!("{} ({} lives)", self.name, self.lives)
    }

    fn sound(&self) -> String {
        String::from("meow")
    }
}

fn main() {}
