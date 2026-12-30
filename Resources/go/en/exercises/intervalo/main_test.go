package main

import "testing"

var (
	morning  = Interval{Start: 540, End: 600} // 9:00 to 10:00
	coffee   = Interval{Start: 570, End: 585} // 9:30 to 9:45
	next     = Interval{Start: 600, End: 660} // 10:00 to 11:00
	lunch    = Interval{Start: 720, End: 780} // 12:00 to 13:00
	crossing = Interval{Start: 580, End: 620} // 9:40 to 10:20
	empty    = Interval{Start: 570, End: 570} // 9:30 to 9:30, no minutes
)

// From 9:00 to 10:00 is 60 minutes
func TestDuration(t *testing.T) {
	check(t, "morning.Duration()", morning.Duration(), 60)
	check(t, "coffee.Duration()", coffee.Duration(), 15)
}

// One interval runs into the other
func TestCrossing(t *testing.T) {
	check(t, "morning.Overlaps(crossing)", morning.Overlaps(crossing), true)
	check(t, "crossing.Overlaps(morning)", crossing.Overlaps(morning), true)
}

// One interval entirely inside the other
func TestInside(t *testing.T) {
	check(t, "morning.Overlaps(coffee)", morning.Overlaps(coffee), true)
	check(t, "coffee.Overlaps(morning)", coffee.Overlaps(morning), true)
}

// Ending when the other starts is not overlapping
func TestTouching(t *testing.T) {
	check(t, "morning.Overlaps(next)", morning.Overlaps(next), false)
	check(t, "next.Overlaps(morning)", next.Overlaps(morning), false)
}

// Far from each other
func TestApart(t *testing.T) {
	check(t, "morning.Overlaps(lunch)", morning.Overlaps(lunch), false)
	check(t, "lunch.Overlaps(morning)", lunch.Overlaps(morning), false)
}

// An interval with no minutes overlaps nothing
func TestEmpty(t *testing.T) {
	check(t, "morning.Overlaps(empty)", morning.Overlaps(empty), false)
	check(t, "empty.Overlaps(morning)", empty.Overlaps(morning), false)
}

// The same time, or the same start
func TestSameStart(t *testing.T) {
	check(t, "morning.Overlaps(morning)", morning.Overlaps(morning), true)
	long := Interval{Start: 540, End: 660} // 9:00 to 11:00
	check(t, "morning.Overlaps(long)", morning.Overlaps(long), true)
	check(t, "long.Overlaps(morning)", long.Overlaps(morning), true)
}
