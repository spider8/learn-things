use std::fmt;

struct List(Vec<String>);

impl fmt::Display for List {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        if self.0.is_empty() {
            return write!(f, "(empty)");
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

fn show(items: Vec<String>) -> String {
    List(items).to_string()
}

fn main() {
    println!("{}", show(vec![String::from("bread"), String::from("milk")]));
}
