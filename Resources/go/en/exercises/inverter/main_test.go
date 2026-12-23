package main

import "testing"

// An even number of elements
func TestEven(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Reverse(v)
	check(t, "[1 2 3 4] reversed", v, []int{4, 3, 2, 1})
}

// An odd number: the middle one stays put
func TestOdd(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Reverse(v)
	check(t, "[1 2 3 4 5] reversed", v, []int{5, 4, 3, 2, 1})
}

// A single element, and none
func TestSmall(t *testing.T) {
	one := []int{7}
	Reverse(one)
	check(t, "[7] reversed", one, []int{7})
	var empty []int
	Reverse(empty)
	check(t, "len of the empty slice reversed", len(empty), 0)
}

// No other slice is created
func TestNoOther(t *testing.T) {
	v := make([]int, 1000)
	check(t, "slices created to reverse a thousand numbers", testing.AllocsPerRun(10, func() { Reverse(v) }), 0)
}

// Only the part passed in changes
func TestPart(t *testing.T) {
	v := []int{1, 2, 3, 4, 5}
	Reverse(v[1:4])
	check(t, "[1 2 3 4 5] with the middle reversed", v, []int{1, 4, 3, 2, 5})
}
