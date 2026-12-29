use std::fmt;

#[derive(Debug)]
struct Degrees(f64);

impl fmt::Display for Degrees {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        write!(f, "{} °C", self.0)
    }
}

fn main() {
    let room = Degrees(21.5);
    let text = room.to_string();
    println!("{text} | {room:?}");
}
