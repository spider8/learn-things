// Funciona, mas conta posições à mão. Refatore para percorrer os itens
// sem índices: os testes continuam os mesmos.

fn soma_dos_pares(valores: &[i32]) -> i32 {
    let mut total = 0;
    for i in 0..valores.len() {
        if valores[i] % 2 == 0 {
            total += valores[i];
        }
    }
    total
}

fn dobrar_todos(valores: &mut Vec<i32>) {
    for i in 0..valores.len() {
        valores[i] *= 2;
    }
}

fn maior(valores: &[i32]) -> Option<i32> {
    if valores.len() == 0 {
        return None;
    }
    let mut m = valores[0];
    for i in 1..valores.len() {
        if valores[i] > m {
            m = valores[i];
        }
    }
    Some(m)
}

fn main() {
    let mut numeros = vec![3, 8, 5, 2];
    println!("{}", soma_dos_pares(&numeros));
    dobrar_todos(&mut numeros);
    println!("{numeros:?} {:?}", maior(&numeros));
}
