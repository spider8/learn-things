package main

import (
	"fmt"
	"testing"
)

// Both ends of the week
func TestEnds(t *testing.T) {
	check(t, "Sunday.String()", Sunday.String(), "sunday")
	check(t, "Saturday.String()", Saturday.String(), "saturday")
}

// Every day, in order
func TestAll(t *testing.T) {
	var all []string
	for d := Sunday; d <= Saturday; d++ {
		all = append(all, d.String())
	}
	check(t, "the seven days", all, []string{"sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"})
}

// fmt uses the method
func TestFmt(t *testing.T) {
	check(t, `fmt.Sprint("today is ", Wednesday)`, fmt.Sprint("today is ", Wednesday), "today is wednesday")
}

// Outside the list
func TestInvalid(t *testing.T) {
	check(t, "Day(7).String()", Day(7).String(), "Day(7)")
	check(t, "Day(9).String()", Day(9).String(), "Day(9)")
	check(t, "Day(-1).String()", Day(-1).String(), "Day(-1)")
}
