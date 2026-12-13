package main

import "testing"

var class = map[string]int{"Ana": 7, "Bruno": 0, "Carla": 10}

// Those who have a grade
func TestWithGrade(t *testing.T) {
	check(t, `Status(class, "Ana")`, Status(class, "Ana"), "grade 7")
	check(t, `Status(class, "Carla")`, Status(class, "Carla"), "grade 10")
}

// Zero is a grade
func TestZero(t *testing.T) {
	check(t, `Status(class, "Bruno")`, Status(class, "Bruno"), "grade 0")
}

// Someone who isn't in the map
func TestMissing(t *testing.T) {
	check(t, `Status(class, "Davi")`, Status(class, "Davi"), "no grade")
}

// A nil map can be read too
func TestNilMap(t *testing.T) {
	check(t, `Status(nil, "Ana")`, Status(nil, "Ana"), "no grade")
}
