package main

import "sync"

// Account has a unique number and a balance that several goroutines change.
type Account struct {
	mu      sync.Mutex
	number  int
	balance int
}

// Transfer moves amount from one account to another, or returns false if the balance doesn't cover it.
func Transfer(from, to *Account, amount int) bool {
	first, second := from, to
	if second.number < first.number {
		first, second = second, first
	}
	first.mu.Lock()
	defer first.mu.Unlock()
	second.mu.Lock()
	defer second.mu.Unlock()

	if amount > from.balance {
		return false
	}
	from.balance -= amount
	to.balance += amount
	return true
}
