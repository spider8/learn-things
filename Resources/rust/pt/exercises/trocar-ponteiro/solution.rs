fn trocar<T>(itens: &mut [T], i: usize, j: usize) -> bool {
    if i >= itens.len() || j >= itens.len() {
        return false;
    }
    if i == j {
        return true;
    }
    let ptr = itens.as_mut_ptr();
    // SAFETY: `i` e `j` são menores que `itens.len()`, logo os dois ponteiros
    // são válidos para leitura e escrita e estão alinhados.
    unsafe {
        std::ptr::swap(ptr.add(i), ptr.add(j));
    }
    true
}

fn main() {
    let mut v = [10, 20, 30];
    trocar(&mut v, 0, 2);
    println!("{v:?}");
}
