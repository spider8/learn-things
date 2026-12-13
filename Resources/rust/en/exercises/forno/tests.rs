use super::*;

/// After 30 minutes in the oven, 10 are left
#[test]
fn ten_left() {
    assert_eq!(minutes_left(30), 10);
}

/// Just put in, all 40 are left
#[test]
fn just_put_in() {
    assert_eq!(minutes_left(0), 40);
}

/// Past its time: zero left, without overflowing
#[test]
fn past_its_time() {
    assert_eq!(minutes_left(45), 0);
}

/// One layer takes 3 minutes to prepare
#[test]
fn one_layer() {
    assert_eq!(prep_time(1), 3);
}

/// Four layers take 12 minutes
#[test]
fn four_layers() {
    assert_eq!(prep_time(4), 12);
}

/// The total adds the preparation and the time in the oven
#[test]
fn total() {
    assert_eq!(total_time(4, 30), 42);
    assert_eq!(total_time(1, 0), 3);
}
