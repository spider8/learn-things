package main

import "sync"

type Conta struct {
	mu     sync.Mutex
	numero int
	saldo  int
}

func Transferir(de, para *Conta, valor int) bool {
	de.mu.Lock()
	if valor > de.saldo {
		de.mu.Unlock()
		return false
	}
	de.saldo -= valor
	de.mu.Unlock()

	para.mu.Lock()
	para.saldo += valor
	para.mu.Unlock()
	return true
}
