use std::fmt;

#[derive(Debug)]
struct Graus(f64);

impl fmt::Display for Graus {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} °C", self.0)
    }
}

fn main() {
    let sala = Graus(21.5);
    let texto = sala.to_string();
    println!("{texto} | {sala:?}");
}
