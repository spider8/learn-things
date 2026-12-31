package main

import "sync"

// Account tem um número único e um saldo que várias goroutines mudam.
type Account struct {
	mu      sync.Mutex
	number  int
	balance int
}

// Transfer passa valor de uma conta para outra, ou devolve false se o saldo não der.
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
