package main

import "sync"

// Account is a balance that several goroutines use at the same time.
type Account struct {
	mu      sync.Mutex
	balance int
}

// Balance returns the current balance.
func (a *Account) Balance() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.balance
}

// Withdraw takes amount out of the balance, or returns false when it doesn't cover it.
func (a *Account) Withdraw(amount int) bool {
	if amount > a.Balance() {
		return false
	}
	a.mu.Lock()
	defer a.mu.Unlock()
	a.balance -= amount
	return true
}
