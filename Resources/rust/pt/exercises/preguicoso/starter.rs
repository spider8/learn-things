fn main() {
    let v = vec![1, 2, 3];
    let dobrados = v.iter().map(|x| {
        println!("dobrando {x}");
        x * 2
    });
    println!("antes da soma");
    let total: i32 = dobrados.sum();
    println!("{total}");
}
