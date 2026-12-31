async fn notify() {
    println!("dentro");
}

fn main() {
    let _fut = notify();
    println!("fim");
}
