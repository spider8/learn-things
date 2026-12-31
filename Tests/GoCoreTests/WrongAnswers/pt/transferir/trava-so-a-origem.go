package main

import "sync"

type Account struct {
	mu      sync.Mutex
	number  int
	balance int
}

func Transfer(from, to *Account, amount int) bool {
	from.mu.Lock()
	defer from.mu.Unlock()
	if amount > from.balance {
		return false
	}
	from.balance -= amount
	to.balance += amount
	return true
}
