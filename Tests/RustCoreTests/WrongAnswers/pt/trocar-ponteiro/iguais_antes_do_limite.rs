// Responde true para índices iguais antes de conferir se eles existem.
fn safe_swap<T>(slice: &mut [T], i: usize, j: usize) -> bool {
    if i == j {
        return true;
    }
    if i >= slice.len() || j >= slice.len() {
        return false;
    }
    slice.swap(i, j);
    true
}

fn main() {}
