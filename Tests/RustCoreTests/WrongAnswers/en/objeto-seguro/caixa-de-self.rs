// Box<Self> still mentions Self: the trait stays incompatible with dyn.
trait Describable {
    fn label(&self) -> String;
    fn clone_it(&self) -> Box<Self>;
}

#[derive(Clone)]
struct Tag(String);

impl Describable for Tag {
    fn label(&self) -> String { self.0.clone() }
    fn clone_it(&self) -> Box<Self> { Box::new(self.clone()) }
}

fn join_labels(items: &[&dyn Describable]) -> String {
    items.iter().map(|i| i.label()).collect::<Vec<_>>().join(", ")
}

fn main() {
    let a = Tag("Rust".into());
    println!("{}", join_labels(&[&a]));
}
