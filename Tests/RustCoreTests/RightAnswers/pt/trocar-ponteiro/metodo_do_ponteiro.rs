fn trocar<T>(itens: &mut [T], i: usize, j: usize) -> bool {
    if i >= itens.len() || j >= itens.len() {
        return false;
    }
    if i == j {
        return true;
    }
    let ptr = itens.as_mut_ptr();
    unsafe { ptr.add(i).swap(ptr.add(j)) };
    true
}

fn main() {
    let mut v = [10, 20, 30];
    trocar(&mut v, 0, 2);
    println!("{v:?}");
}
