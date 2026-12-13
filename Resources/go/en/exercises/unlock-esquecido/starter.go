package main

import (
	"fmt"
	"sync"
)

type Account struct {
	mu      sync.Mutex
	balance int
}

func (a *Account) Withdraw(amount int) bool {
	a.mu.Lock()
	if amount > a.balance {
		return false
	}
	a.balance -= amount
	a.mu.Unlock()
	return true
}

func main() {
	a := &Account{balance: 100}
	fmt.Println(a.Withdraw(500))
	fmt.Println(a.Withdraw(50))
}
