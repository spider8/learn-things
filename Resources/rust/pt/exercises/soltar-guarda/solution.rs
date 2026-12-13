use std::cell::RefCell;

fn anexar(v: &RefCell<Vec<i32>>, x: i32) -> usize {
    {
        let mut guard = v.borrow_mut();
        guard.push(x);
    }
    v.borrow().len()
}

fn main() {
    let v = RefCell::new(vec![]);
    println!("{}", anexar(&v, 5));
}
