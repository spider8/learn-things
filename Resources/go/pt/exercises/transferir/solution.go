package main

import "sync"

// Conta tem um número único e um saldo que várias goroutines mudam.
type Conta struct {
	mu     sync.Mutex
	numero int
	saldo  int
}

// Transferir passa valor de uma conta para outra, ou devolve false se o saldo não der.
func Transferir(de, para *Conta, valor int) bool {
	primeira, segunda := de, para
	if segunda.numero < primeira.numero {
		primeira, segunda = segunda, primeira
	}
	primeira.mu.Lock()
	defer primeira.mu.Unlock()
	segunda.mu.Lock()
	defer segunda.mu.Unlock()

	if valor > de.saldo {
		return false
	}
	de.saldo -= valor
	para.saldo += valor
	return true
}
