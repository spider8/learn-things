package main

import "testing"

// The first three, in order
func TestThree(t *testing.T) {
	check(t, "podium of five names", Podium([]string{"Ana", "Bill", "Cora", "Dan", "Eve"}), []string{"Ana", "Bill", "Cora"})
}

// Fewer than three names: all of them
func TestFew(t *testing.T) {
	check(t, "podium of two names", Podium([]string{"Ana", "Bill"}), []string{"Ana", "Bill"})
	check(t, "len of the podium of nobody", len(Podium(nil)), 0)
}

// An append on the podium doesn't touch the ranking
func TestAppend(t *testing.T) {
	names := []string{"Ana", "Bill", "Cora", "Dan", "Eve"}
	podium := append(Podium(names), "guest")
	check(t, "podium with the guest", podium, []string{"Ana", "Bill", "Cora", "guest"})
	check(t, "ranking after the append", names, []string{"Ana", "Bill", "Cora", "Dan", "Eve"})
}

// Not even when the short list has spare capacity
func TestShortAppend(t *testing.T) {
	everyone := []string{"Ana", "Bill", "Cora", "Dan"}
	_ = append(Podium(everyone[:2]), "guest")
	check(t, "list the two names came from", everyone, []string{"Ana", "Bill", "Cora", "Dan"})
}
