use std::fmt;

struct Lista(Vec<String>);

impl fmt::Display for Lista {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        if self.0.is_empty() {
            return write!(f, "(vazia)");
        }
        for (i, item) in self.0.iter().enumerate() {
            if i > 0 {
                write!(f, ", ")?;
            }
            write!(f, "{item}")?;
        }
        Ok(())
    }
}

fn mostrar(itens: Vec<String>) -> String {
    Lista(itens).to_string()
}

fn main() {
    println!("{}", mostrar(vec![String::from("pão"), String::from("leite")]));
}
