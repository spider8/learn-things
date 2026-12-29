fn main() {
    let mut notas: Vec<i32> = Vec::with_capacity(4);
    notas.push(7);
    let antes = notas.as_ptr();
    for n in [9, 4, 10] {
        notas.push(n);
    }
    println!("{} {} {}", notas.len(), notas.capacity(), antes == notas.as_ptr());
}
