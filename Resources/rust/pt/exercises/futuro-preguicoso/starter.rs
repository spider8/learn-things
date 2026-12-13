async fn avisar() {
    println!("dentro");
}

fn main() {
    let _fut = avisar();
    println!("fim");
}
