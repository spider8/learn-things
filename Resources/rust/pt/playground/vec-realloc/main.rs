fn trace(label: &str, mut v: Vec<i32>, total: usize) {
    let mut reallocs = 0usize;
    let mut last_ptr = v.as_ptr();
    let mut last_cap = v.capacity();
    for i in 0..total as i32 {
        v.push(i);
        if v.capacity() != last_cap {
            let moved = v.as_ptr() != last_ptr;
            if moved { reallocs += 1; }
            println!("{label:<16} len={:>2} cap={:>2} ptr={:p} {}", v.len(), v.capacity(), v.as_ptr(), if moved { "(realocou)" } else { "" });
            last_ptr = v.as_ptr();
            last_cap = v.capacity();
        }
    }
    println!("=> {label}: {reallocs} mudanças de bloco no heap\n");
}

fn main() {
    trace("Vec::new()", Vec::new(), 33);
    trace("with_capacity(33)", Vec::with_capacity(33), 33);
}
