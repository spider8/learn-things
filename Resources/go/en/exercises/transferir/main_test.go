package main

import (
	"sync"
	"testing"
	"time"
)

// finished waits for the group, but not forever.
func finished(wg *sync.WaitGroup) bool {
	done := make(chan struct{})
	go func() { wg.Wait(); close(done) }()
	select {
	case <-done:
		return true
	case <-time.After(2 * time.Second):
		return false
	}
}

// One transfer at a time
func TestSimple(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 10}
	check(t, "Transfer(a, b, 30) with 100 in a", Transfer(a, b, 30), true)
	check(t, "balances afterwards", []int{a.balance, b.balance}, []int{70, 40})
	check(t, "Transfer(b, a, 41) with 40 in b", Transfer(b, a, 41), false)
	check(t, "Transfer(b, a, 40) with 40 in b", Transfer(b, a, 40), true)
	check(t, "balances at the end", []int{a.balance, b.balance}, []int{110, 0})
}

// Thousands of opposite transfers at the same time
func TestOppositeDirections(t *testing.T) {
	a, b := &Account{number: 1, balance: 1000}, &Account{number: 2, balance: 1000}
	var wg sync.WaitGroup
	for range 4 {
		wg.Go(func() {
			for range 3000 {
				Transfer(a, b, 1)
			}
		})
		wg.Go(func() {
			for range 3000 {
				Transfer(b, a, 1)
			}
		})
	}
	if !finished(&wg) {
		t.Fatal("the transfers got stuck: nobody finished in 2 seconds")
	}
	check(t, "the sum of both accounts", a.balance+b.balance, 2000)
}

// Money never disappears along the way
func TestNoMoneyInTransit(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 100}
	var wg sync.WaitGroup
	wg.Go(func() {
		for range 5000 {
			Transfer(a, b, 1)
			Transfer(b, a, 1)
		}
	})
	wrong := 0
	wg.Go(func() {
		for range 5000 {
			a.mu.Lock()
			b.mu.Lock()
			if a.balance+b.balance != 200 {
				wrong++
			}
			b.mu.Unlock()
			a.mu.Unlock()
		}
	})
	if !finished(&wg) {
		t.Fatal("the one adding up the balances got stuck with the transfer")
	}
	check(t, "times the sum wasn't 200", wrong, 0)
}

// Three accounts: each transfer holds both of its own until the end
func TestThreeAccounts(t *testing.T) {
	accounts := []*Account{{number: 1, balance: 1000}, {number: 2, balance: 1000}, {number: 3, balance: 1000}}
	var wg sync.WaitGroup
	for i := range accounts {
		for j := range accounts {
			if i != j {
				wg.Go(func() {
					for range 100_000 {
						Transfer(accounts[i], accounts[j], 1)
					}
				})
			}
		}
	}
	if !finished(&wg) {
		t.Fatal("the transfers got stuck: nobody finished in 2 seconds")
	}
	check(t, "the sum of the three accounts", accounts[0].balance+accounts[1].balance+accounts[2].balance, 3000)
}

// The one with the smaller number is locked first
func TestLockOrder(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 100}
	a.mu.Lock()
	var wg sync.WaitGroup
	wg.Go(func() { Transfer(b, a, 1) })
	time.Sleep(20 * time.Millisecond)
	free := b.mu.TryLock()
	if free {
		b.mu.Unlock()
	}
	a.mu.Unlock()
	check(t, "account 2 free while Transfer(b, a, 1) waits for account 1", free, true)
	check(t, "the transfer finished", finished(&wg), true)
}
