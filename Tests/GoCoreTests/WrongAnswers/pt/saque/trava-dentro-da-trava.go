package main

import "sync"

// Account é um saldo que várias goroutines usam ao mesmo tempo.
type Account struct {
	mu      sync.Mutex
	balance int
}

// Balance devolve o saldo atual.
func (a *Account) Balance() int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.balance
}

// Withdraw tira valor do saldo, ou devolve false quando ele não cobre.
func (a *Account) Withdraw(amount int) bool {
	a.mu.Lock()
	defer a.mu.Unlock()
	if amount > a.Balance() {
		return false
	}
	a.balance -= amount
	return true
}
