fn acompanhar(nome: &str, mut v: Vec<i32>, total: usize) {
    let mut realocacoes = 0usize;
    let mut ultimo_ptr = v.as_ptr();
    let mut ultima_cap = v.capacity();
    for i in 0..total as i32 {
        v.push(i);
        if v.capacity() != ultima_cap {
            let mudou_ptr = v.as_ptr() != ultimo_ptr;
            if mudou_ptr { realocacoes += 1; }
            println!("{nome:<16} len={:>2} cap={:>2} ptr={:p} {}", v.len(), v.capacity(), v.as_ptr(), if mudou_ptr { "(realocou)" } else { "" });
            ultimo_ptr = v.as_ptr();
            ultima_cap = v.capacity();
        }
    }
    println!("=> {nome}: {realocacoes} mudanças de bloco no heap\n");
}

fn main() {
    acompanhar("Vec::new()", Vec::new(), 33);
    acompanhar("with_capacity(33)", Vec::with_capacity(33), 33);
}
