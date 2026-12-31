use std::fmt;

// `Vec` e `Display` são de fora. Dê o `Display` a um tipo seu.

impl fmt::Display for Vec<String> {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        if self.is_empty() {
            return write!(f, "(vazia)");
        }
        for (i, item) in self.iter().enumerate() {
            if i > 0 {
                write!(f, ", ")?;
            }
            write!(f, "{item}")?;
        }
        Ok(())
    }
}

fn show(items: Vec<String>) -> String {
    items.to_string()
}

fn main() {
    println!("{}", show(vec![String::from("pão"), String::from("leite")]));
}
