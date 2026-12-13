package main

import "testing"

// An ordinary list
func TestOrdinary(t *testing.T) {
	check(t, "ParallelSum([1 2 3 4 5])", ParallelSum([]int{1, 2, 3, 4, 5}), 15)
}

// A large list
func TestLarge(t *testing.T) {
	v := make([]int, 1000)
	for i := range v {
		v[i] = i + 1
	}
	check(t, "ParallelSum(1..1000)", ParallelSum(v), 500500)
}

// Empty and with one element
func TestSmall(t *testing.T) {
	check(t, "ParallelSum(nil)", ParallelSum(nil), 0)
	check(t, "ParallelSum([7])", ParallelSum([]int{7}), 7)
}
