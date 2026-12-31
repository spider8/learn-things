fn safe_swap<T>(s: &mut [T], i: usize, j: usize) -> bool {
    s.swap(i, j);
    true
}
