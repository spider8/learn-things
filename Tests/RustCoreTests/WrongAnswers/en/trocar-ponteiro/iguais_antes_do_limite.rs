// Answers true for equal indices before checking that they exist.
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
