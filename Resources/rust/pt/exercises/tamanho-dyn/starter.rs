use std::mem::size_of;

trait Falar {
    fn dizer(&self) -> &str;
}

fn main() {
    let ratio = size_of::<Box<dyn Falar>>() / size_of::<Box<i32>>();
    println!("{ratio}");
}
