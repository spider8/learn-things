fn report(grades: &mut Vec<u32>, extra: u32) -> String {
    grades.push(extra);
    let highest = grades.iter().max().unwrap();
    format!("maior antes: {highest}; agora: {grades:?}")
}

fn main() {}
