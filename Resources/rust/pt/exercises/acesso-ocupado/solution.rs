use std::cell::RefCell;
use std::rc::Rc;

fn tentar(v: &Rc<RefCell<Vec<i32>>>, x: i32) -> bool {
    match v.try_borrow_mut() {
        Ok(mut guard) => { guard.push(x); true }
        Err(_) => false,
    }
}

fn main() {
    let v = Rc::new(RefCell::new(vec![]));
    println!("{}", tentar(&v, 2));
}
