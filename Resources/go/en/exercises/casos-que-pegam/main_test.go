package main

import "testing"

// failures counts the lines of the table where the function returns something else.
func failures(shipping func(int) int) int {
	n := 0
	for _, c := range Cases() {
		if shipping(c.Value) != c.Want {
			n++
		}
	}
	return n
}

// The correct version passes on every line
func TestCorrect(t *testing.T) {
	correct := func(value int) int {
		if value == 0 || value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "the table has at least one line", len(Cases()) > 0, true)
	check(t, "lines where the correct version fails", failures(correct), 0)
}

// Catches the one that charges an order of 100
func TestChargesHundred(t *testing.T) {
	faulty := func(value int) int {
		if value == 0 || value > 100 {
			return 0
		}
		return 15
	}
	check(t, "some line catches the fault", failures(faulty) > 0, true)
}

// Catches the one that ships free too early
func TestFreeTooEarly(t *testing.T) {
	faulty := func(value int) int {
		if value == 0 || value >= 99 {
			return 0
		}
		return 15
	}
	check(t, "some line catches the fault", failures(faulty) > 0, true)
}

// Catches the one that charges the empty order
func TestChargesEmpty(t *testing.T) {
	faulty := func(value int) int {
		if value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "some line catches the fault", failures(faulty) > 0, true)
}

// Catches the one that doesn't charge the smallest order
func TestSkipsOne(t *testing.T) {
	faulty := func(value int) int {
		if value <= 1 || value >= 100 {
			return 0
		}
		return 15
	}
	check(t, "some line catches the fault", failures(faulty) > 0, true)
}
