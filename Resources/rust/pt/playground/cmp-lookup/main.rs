use std::collections::{BTreeSet, HashSet};
use std::time::Instant;

fn main() {
    let data: Vec<u32> = (0..10_000).collect();
    let hash: HashSet<u32> = data.iter().copied().collect();
    let tree: BTreeSet<u32> = data.iter().copied().collect();
    let queries: Vec<u32> = (0..2_000).map(|i| i * 7 % 12_000).collect();

    let t1 = Instant::now();
    let a = queries.iter().filter(|x| data.contains(x)).count();
    let d1 = t1.elapsed();

    let t2 = Instant::now();
    let b = queries.iter().filter(|x| tree.contains(x)).count();
    let d2 = t2.elapsed();

    let t3 = Instant::now();
    let c = queries.iter().filter(|x| hash.contains(x)).count();
    let d3 = t3.elapsed();

    assert_eq!(a, b);
    assert_eq!(b, c);
    println!("Vec::contains      O(n)    : {d1:>10?} ({a} achados)");
    println!("BTreeSet::contains O(log n): {d2:>10?} ({b} achados)");
    println!("HashSet::contains  O(1)    : {d3:>10?} ({c} achados)");
}
