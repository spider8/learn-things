fn report(grades: &mut Vec<u32>, extra: u32) -> String {
    grades.push(extra);
    let highest = grades.iter().max().unwrap();
    format!("highest before: {highest}; now: {grades:?}")
}

fn main() {}
