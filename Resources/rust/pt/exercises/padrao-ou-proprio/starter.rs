trait Saudacao {
    fn nome(&self) -> String;

    fn ola(&self) -> String {
        format!("Olá, {}!", self.nome())
    }
}

struct Ana;
struct Bob;

impl Saudacao for Ana {
    fn nome(&self) -> String {
        String::from("Ana")
    }
}

impl Saudacao for Bob {
    fn nome(&self) -> String {
        String::from("Bob")
    }

    fn ola(&self) -> String {
        format!("Hello, {}!", self.nome())
    }
}

fn main() {
    println!("{}", Ana.ola());
    println!("{}", Bob.ola());
}
