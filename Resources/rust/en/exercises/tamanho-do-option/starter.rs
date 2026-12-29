fn main() {
    let a = size_of::<Option<u32>>();
    let b = size_of::<Option<bool>>();
    let c = size_of::<Option<&u32>>();
    println!("{a} {b} {c}");
}
