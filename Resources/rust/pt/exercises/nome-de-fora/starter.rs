fn main() {
    let x = 4;
    {
        let x = x + 2;
        print!("{x} ");
    }
    println!("{x}");
}
