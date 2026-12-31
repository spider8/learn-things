trait Greeting {
    fn name(&self) -> String;

    fn hello(&self) -> String {
        format!("Olá, {}!", self.name())
    }
}

struct Ana;
struct Bob;

impl Greeting for Ana {
    fn name(&self) -> String {
        String::from("Ana")
    }
}

impl Greeting for Bob {
    fn name(&self) -> String {
        String::from("Bob")
    }

    fn hello(&self) -> String {
        format!("Hello, {}!", self.name())
    }
}

fn main() {
    println!("{}", Ana.hello());
    println!("{}", Bob.hello());
}
