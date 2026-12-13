fn trocar<T>(fatia: &mut [T], i: usize, j: usize) -> bool {
    if i >= fatia.len() || j >= fatia.len() {
        return false;
    }
    if i == j {
        return true;
    }
    let ptr = fatia.as_mut_ptr();
    // SAFETY: `i` e `j` são menores que `fatia.len()` e distintos entre si,
    // logo ambos os ponteiros são válidos, alinhados e não se sobrepõem.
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
