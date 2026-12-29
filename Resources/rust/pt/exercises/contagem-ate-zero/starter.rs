// Conserte o laço: de `n` até 0, com o zero.

fn contar(n: u32) -> Vec<u32> {
    let mut numeros = Vec::new();
    let mut i = n;
    while i {
        numeros.push(i);
        i -= 1;
    }
    numeros
}

fn main() {
    println!("{:?}", contar(3));
}
