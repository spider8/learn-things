// Responde true para índices iguais antes de conferir se eles existem.
fn trocar<T>(itens: &mut [T], i: usize, j: usize) -> bool {
    if i == j {
        return true;
    }
    if i >= itens.len() || j >= itens.len() {
        return false;
    }
    itens.swap(i, j);
    true
}

fn main() {}
