package main

import (
	"fmt"
	"testing"
)

// Divisible by 4 and not by 100
func TestOrdinary(t *testing.T) {
	cases := []struct {
		year int
		want bool
	}{
		{2024, true},
		{1996, true},
		{2023, false},
		{2019, false},
	}
	for _, c := range cases {
		check(t, fmt.Sprintf("IsLeap(%d)", c.year), IsLeap(c.year), c.want)
	}
}

// The centuries
func TestCenturies(t *testing.T) {
	cases := []struct {
		year int
		want bool
	}{
		{1900, false},
		{2100, false},
		{2000, true},
		{1600, true},
	}
	for _, c := range cases {
		check(t, fmt.Sprintf("IsLeap(%d)", c.year), IsLeap(c.year), c.want)
	}
}
