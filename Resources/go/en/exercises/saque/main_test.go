package main

import (
	"sync"
	"sync/atomic"
	"testing"
)

// Simple withdrawals
func TestSimple(t *testing.T) {
	a := &Account{balance: 100}
	check(t, "Withdraw(30) with 100", a.Withdraw(30), true)
	check(t, "Withdraw(80) with 70", a.Withdraw(80), false)
	check(t, "Withdraw(70) with 70", a.Withdraw(70), true)
	check(t, "the final balance", a.Balance(), 0)
}

// A thousand goroutines trying to withdraw 10 from a balance of 5000
func TestRace(t *testing.T) {
	a := &Account{balance: 5000}
	var accepted atomic.Int64
	var wg sync.WaitGroup
	for range 1000 {
		wg.Go(func() {
			if a.Withdraw(10) {
				accepted.Add(1)
			}
		})
	}
	wg.Wait()
	check(t, "accepted withdrawals", accepted.Load(), int64(500))
	check(t, "the final balance", a.Balance(), 0)
}

// Several requests for the last withdrawal, many times
func TestLastWithdrawal(t *testing.T) {
	wrong := 0
	for range 10_000 {
		a := &Account{balance: 10}
		var accepted atomic.Int64
		var wg sync.WaitGroup
		start := make(chan struct{})
		for range 8 {
			wg.Go(func() {
				<-start
				if a.Withdraw(10) {
					accepted.Add(1)
				}
			})
		}
		close(start)
		wg.Wait()
		if accepted.Load() != 1 {
			wrong++
		}
	}
	check(t, "in ten thousand accounts with money for just one withdrawal, how many didn't accept exactly one", wrong, 0)
}
