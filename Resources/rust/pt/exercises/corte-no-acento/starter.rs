fn main() {
    let name = String::from("Belém do Pará");
    let start = &name[..4];
    println!("{start}");
    let short = &name[..5];
    println!("{short}");
}
