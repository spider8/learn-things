package main

import "sync"

type Account struct {
	mu      sync.Mutex
	number  int
	balance int
}

func Transfer(from, to *Account, amount int) bool {
	from.mu.Lock()
	if amount > from.balance {
		from.mu.Unlock()
		return false
	}
	from.balance -= amount
	from.mu.Unlock()

	to.mu.Lock()
	to.balance += amount
	to.mu.Unlock()
	return true
}
