fn main() {
    let mut grades: Vec<i32> = Vec::with_capacity(4);
    grades.push(7);
    let before = grades.as_ptr();
    for n in [9, 4, 10] {
        grades.push(n);
    }
    println!("{} {} {}", grades.len(), grades.capacity(), before == grades.as_ptr());
}
