package main

import "testing"

// A mix of even and odd
func TestMix(t *testing.T) {
	check(t, "Evens([1 2 3 4 6 7])", Evens([]int{1, 2, 3, 4, 6, 7}), []int{2, 4, 6})
}

// Zero and negative numbers can be even too
func TestZeroAndNegatives(t *testing.T) {
	check(t, "Evens([-4 -3 0 5])", Evens([]int{-4, -3, 0, 5}), []int{-4, 0})
}

// No even numbers, nothing comes back
func TestNone(t *testing.T) {
	check(t, "len(Evens([1 3 5]))", len(Evens([]int{1, 3, 5})), 0)
}

// The slice it receives stays the same
func TestUntouched(t *testing.T) {
	v := []int{1, 2, 3, 4}
	Evens(v)
	check(t, "v after Evens(v)", v, []int{1, 2, 3, 4})
}

// Changing the result doesn't change the slice it receives, even when every number is even
func TestNewSlice(t *testing.T) {
	v := []int{2, 4, 6}
	evens := Evens(v)
	check(t, "Evens([2 4 6])", evens, []int{2, 4, 6})
	for i := range evens {
		evens[i] = 0
	}
	check(t, "v after zeroing the result", v, []int{2, 4, 6})
}
