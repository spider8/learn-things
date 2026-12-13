package main

import "sync"

type Account struct {
	mu      sync.Mutex
	balance int
}

func (a *Account) Balance() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.balance
}

// Checks and subtracts without locking.
func (a *Account) Withdraw(amount int) bool {
	if amount > a.balance {
		return false
	}
	a.balance -= amount
	return true
}
