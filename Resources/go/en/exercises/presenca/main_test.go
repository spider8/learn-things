package main

import (
	"sync"
	"testing"
)

// A single turnstile
func TestOneTurnstile(t *testing.T) {
	a := NewAttendance()
	a.Mark("Ana")
	a.Mark("Ana")
	a.Mark("Bruno")
	check(t, `Count("Ana")`, a.Count("Ana"), 2)
	check(t, `Count("Bruno")`, a.Count("Bruno"), 1)
	check(t, `Count("Carla")`, a.Count("Carla"), 0)
}

// Fifty turnstiles at the same time
func TestManyTurnstiles(t *testing.T) {
	a := NewAttendance()
	names := []string{"Ana", "Bruno", "Carla", "Davi"}
	var wg sync.WaitGroup
	for range 50 {
		wg.Go(func() {
			for range 200 {
				for _, n := range names {
					a.Mark(n)
				}
			}
		})
	}
	wg.Wait()
	for _, n := range names {
		check(t, "Count("+n+")", a.Count(n), 10000)
	}
}

// Reading while the turnstiles mark
func TestReadingAlong(t *testing.T) {
	a := NewAttendance()
	var wg sync.WaitGroup
	for range 20 {
		wg.Go(func() {
			for range 200 {
				a.Mark("Ana")
				_ = a.Count("Ana")
			}
		})
	}
	wg.Wait()
	check(t, `Count("Ana")`, a.Count("Ana"), 4000)
}
