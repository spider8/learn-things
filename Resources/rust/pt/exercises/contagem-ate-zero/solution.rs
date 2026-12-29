fn contar(n: u32) -> Vec<u32> {
    let mut numeros = Vec::new();
    for i in (0..=n).rev() {
        numeros.push(i);
    }
    numeros
}

fn main() {
    println!("{:?}", contar(3));
}
