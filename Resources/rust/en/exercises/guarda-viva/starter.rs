fn main() {
    use std::cell::RefCell;
    let cell = RefCell::new(3);
    let guard = cell.borrow();
    assert_eq!(*guard, 3);
    *cell.borrow_mut() += 1;
    println!("{}", cell.borrow());
}
