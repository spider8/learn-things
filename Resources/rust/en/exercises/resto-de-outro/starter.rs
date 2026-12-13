struct Order {
    customer: String,
    items: u32,
    paid: bool,
}

fn main() {
    let first = Order { customer: String::from("Sam"), items: 2, paid: false };
    let second = Order { paid: true, ..first };
    println!("{} {}", second.customer, second.paid);
    println!("{} {}", first.items, first.paid);
}
