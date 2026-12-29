use std::fmt;

// `Vec` and `Display` come from outside. Give the `Display` to a type of yours.

impl fmt::Display for Vec<String> {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        if self.is_empty() {
            return write!(f, "(empty)");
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
    println!("{}", show(vec![String::from("bread"), String::from("milk")]));
}
