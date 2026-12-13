fn main() {
    let mut cities = vec![String::from("Boston"), String::from("Denver")];
    let first = &cities[0];
    println!("first: {first}");
    cities.push(String::from("Austin"));
    println!("{} cities", cities.len());
}
