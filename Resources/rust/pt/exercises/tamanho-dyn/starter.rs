use std::mem::size_of;

trait Speak {
    fn say(&self) -> &str;
}

fn main() {
    let ratio = size_of::<Box<dyn Speak>>() / size_of::<Box<i32>>();
    println!("{ratio}");
}
