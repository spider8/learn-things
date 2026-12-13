trait Describable {
    fn label(&self) -> String;
    fn clone_it(&self) -> Self where Self: Sized;
}

#[derive(Clone)]
struct Tag(String);

impl Describable for Tag {
    fn label(&self) -> String { self.0.clone() }
    fn clone_it(&self) -> Self { self.clone() }
}

fn join_labels(itens: &[&dyn Describable]) -> String {
    itens.iter().map(|i| i.label()).collect::<Vec<_>>().join(", ")
}

fn main() {
    let a = Tag("Rust".into());
    println!("{}", join_labels(&[&a]));
}
