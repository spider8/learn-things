package main

import "testing"

// Strings by length
func TestStrings(t *testing.T) {
	groups := Group([]string{"ana", "alex", "bia"}, func(s string) int { return len(s) })
	check(t, "groups", groups, map[int][]string{3: {"ana", "bia"}, 4: {"alex"}})
}

// Numbers by a bool, in the order of the list
func TestNumbers(t *testing.T) {
	groups := Group([]int{5, 2, 9, 4, 1}, func(n int) bool { return n%2 == 0 })
	check(t, "groups", groups, map[bool][]int{true: {2, 4}, false: {5, 9, 1}})
}

// The key can be a struct too, and it is asked for once per item
func TestStruct(t *testing.T) {
	type date struct{ year, month int }
	type sale struct {
		date  date
		value int
	}
	calls := 0
	sales := []sale{{date{2026, 1}, 10}, {date{2026, 2}, 20}, {date{2026, 1}, 30}}
	groups := Group(sales, func(s sale) date { calls++; return s.date })
	check(t, "sales in January", len(groups[date{2026, 1}]), 2)
	check(t, "sales in February", len(groups[date{2026, 2}]), 1)
	check(t, "calls to key", calls, 3)
}

// An empty list has no groups
func TestEmpty(t *testing.T) {
	check(t, "how many groups", len(Group([]int{}, func(n int) int { return n })), 0)
}
