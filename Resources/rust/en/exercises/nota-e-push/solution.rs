fn report(grades: &mut Vec<u32>, extra: u32) -> String {
    let highest = *grades.iter().max().unwrap();
    grades.push(extra);
    format!("highest before: {highest}; now: {grades:?}")
}

fn main() {
    let mut grades = vec![7, 9, 4];
    println!("{}", report(&mut grades, 10));
}
