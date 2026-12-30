package main

import (
	"fmt"
	"iter"
	"slices"
	"testing"
)

// endless counts from 1 on and keeps track of how many values it produced.
func endless(produced *int) iter.Seq[int] {
	return func(yield func(int) bool) {
		for i := 1; ; i++ {
			*produced++
			if !yield(i) {
				return
			}
		}
	}
}

// Three from an endless sequence
func TestCuts(t *testing.T) {
	var produced int
	check(t, "the first three", fmt.Sprint(slices.Collect(First(endless(&produced), 3))), "[1 2 3]")
}

// Fewer values than asked for
func TestShort(t *testing.T) {
	check(t, "five from a list of two", fmt.Sprint(slices.Collect(First(slices.Values([]string{"a", "b"}), 5))), "[a b]")
}

// The caller leaves early
func TestBreak(t *testing.T) {
	var produced, seen int
	for v := range First(endless(&produced), 10) {
		seen = v
		if v == 2 {
			break
		}
	}
	check(t, "the last value seen", seen, 2)
	check(t, "values produced up to the break", produced, 2)
}

// Nothing beyond what is needed is produced
func TestNothingExtra(t *testing.T) {
	var produced int
	slices.Collect(First(endless(&produced), 3))
	check(t, "values produced to hand over 3", produced, 3)
	produced = 0
	slices.Collect(First(endless(&produced), 0))
	check(t, "values produced to hand over 0", produced, 0)
	produced = 0
	check(t, "only the first", fmt.Sprint(slices.Collect(First(endless(&produced), 1))), "[1]")
	check(t, "values produced to hand over 1", produced, 1)
}

// The iterator works for more than one loop
func TestAgain(t *testing.T) {
	seq := First(slices.Values([]int{7, 8, 9}), 2)
	slices.Collect(seq)
	check(t, "the second time", fmt.Sprint(slices.Collect(seq)), "[7 8]")
}
