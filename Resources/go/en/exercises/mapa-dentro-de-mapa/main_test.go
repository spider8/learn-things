package main

import "testing"

// The store already has its map
func TestKnownStore(t *testing.T) {
	sales := map[string]map[string]int{"Recife": {"coffee": 2}}
	Record(sales, "Recife", "coffee", 3)
	Record(sales, "Recife", "bread", 1)
	check(t, "sales", sales, map[string]map[string]int{"Recife": {"coffee": 5, "bread": 1}})
}

// The first sale of a new store
func TestNewStore(t *testing.T) {
	sales := map[string]map[string]int{}
	Record(sales, "Olinda", "juice", 4)
	check(t, "sales", sales, map[string]map[string]int{"Olinda": {"juice": 4}})
}

// One store doesn't touch another, and the second sale doesn't erase the first
func TestSeveral(t *testing.T) {
	sales := map[string]map[string]int{}
	Record(sales, "Olinda", "juice", 4)
	Record(sales, "Recife", "juice", 1)
	Record(sales, "Olinda", "coffee", 2)
	Record(sales, "Olinda", "juice", 1)
	check(t, "sales", sales, map[string]map[string]int{"Olinda": {"juice": 5, "coffee": 2}, "Recife": {"juice": 1}})
}
