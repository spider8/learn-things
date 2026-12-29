package main

import (
	"fmt"
	"slices"
	"testing"
)

// The whole count
func TestWhole(t *testing.T) {
	check(t, "Countdown(4)", fmt.Sprint(slices.Collect(Countdown(4))), "[4 3 2 1]")
	check(t, "how many values in Countdown(0)", len(slices.Collect(Countdown(0))), 0)
}

// Leaving halfway
func TestBreak(t *testing.T) {
	var seen []int
	for v := range Countdown(10) {
		seen = append(seen, v)
		if v == 8 {
			break
		}
	}
	check(t, "the values up to the break", fmt.Sprint(seen), "[10 9 8]")
}

// The same iterator, looped over again, starts from the beginning
func TestAgain(t *testing.T) {
	seq := Countdown(3)
	check(t, "the first time", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
	check(t, "the second time", fmt.Sprint(slices.Collect(seq)), "[3 2 1]")
}
