fn safe_swap<T>(slice: &mut [T], i: usize, j: usize) -> bool {
    if i >= slice.len() || j >= slice.len() {
        return false;
    }
    if i == j {
        return true;
    }
    let ptr = slice.as_mut_ptr();
    // SAFETY: `i` e `j` são menores que `slice.len()`, logo os dois ponteiros
    // são válidos para leitura e escrita e estão alinhados.
    unsafe {
        std::ptr::swap(ptr.add(i), ptr.add(j));
    }
    true
}

fn main() {
    let mut v = [10, 20, 30];
    safe_swap(&mut v, 0, 2);
    println!("{v:?}");
}
