trait Descritivel {
    fn rotulo(&self) -> String;
}

#[derive(Clone)]
struct Etiqueta(String);

impl Descritivel for Etiqueta {
    fn rotulo(&self) -> String { self.0.clone() }
}

impl Etiqueta {
    fn clonar(&self) -> Self { self.clone() }
}

fn juntar(itens: &[&dyn Descritivel]) -> String {
    itens.iter().map(|i| i.rotulo()).collect::<Vec<_>>().join(", ")
}

fn main() {
    let a = Etiqueta("Rust".into());
    println!("{}", juntar(&[&a]));
}
