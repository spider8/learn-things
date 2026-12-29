fn contar(n: u32) -> Vec<u32> {
    let mut numeros = Vec::new();
    let mut i = n;
    while i != u32::MAX {
        numeros.push(i);
        i -= 1;
    }
    numeros
}

fn main() {
    println!("{:?}", contar(3));
}
