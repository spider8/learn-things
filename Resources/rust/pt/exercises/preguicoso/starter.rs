fn main() {
    let v = vec![1, 2, 3];
    let doubled = v.iter().map(|x| {
        println!("dobrando {x}");
        x * 2
    });
    println!("antes da soma");
    let total: i32 = doubled.sum();
    println!("{total}");
}
