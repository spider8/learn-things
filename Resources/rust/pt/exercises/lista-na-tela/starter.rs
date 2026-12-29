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

fn mostrar(itens: Vec<String>) -> String {
    itens.to_string()
}

fn main() {
    println!("{}", mostrar(vec![String::from("pão"), String::from("leite")]));
}
