package main

import "sync"

type Conta struct {
	mu     sync.Mutex
	numero int
	saldo  int
}

func Transferir(de, para *Conta, valor int) bool {
	de.mu.Lock()
	defer de.mu.Unlock()
	if valor > de.saldo {
		return false
	}
	de.saldo -= valor
	para.saldo += valor
	return true
}
