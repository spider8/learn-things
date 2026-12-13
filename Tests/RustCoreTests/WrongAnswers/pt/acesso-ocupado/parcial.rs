use std::cell::RefCell;
use std::rc::Rc;

fn tentar(v: &Rc<RefCell<Vec<i32>>>, x: i32) -> bool {
    v.borrow_mut().push(x);
    true
}

fn main() {
    let v = Rc::new(RefCell::new(vec![]));
    println!("{}", tentar(&v, 2));
}
