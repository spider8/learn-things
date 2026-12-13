async fn notify() {
    println!("inside");
}

fn main() {
    let _fut = notify();
    println!("end");
}
