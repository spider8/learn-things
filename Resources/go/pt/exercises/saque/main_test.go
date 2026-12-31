package main

import (
	"sync"
	"sync/atomic"
	"testing"
)

// Saques simples
func TestSimple(t *testing.T) {
	a := &Account{balance: 100}
	check(t, "Withdraw(30) com 100", a.Withdraw(30), true)
	check(t, "Withdraw(80) com 70", a.Withdraw(80), false)
	check(t, "Withdraw(70) com 70", a.Withdraw(70), true)
	check(t, "o saldo final", a.Balance(), 0)
}

// Mil goroutines tentando sacar 10 de um saldo de 5000
func TestRace(t *testing.T) {
	a := &Account{balance: 5000}
	var accepted atomic.Int64
	var wg sync.WaitGroup
	for range 1000 {
		wg.Go(func() {
			if a.Withdraw(10) {
				accepted.Add(1)
			}
		})
	}
	wg.Wait()
	check(t, "saques aceitos", accepted.Load(), int64(500))
	check(t, "o saldo final", a.Balance(), 0)
}

// Vários pedidos para o último saque, muitas vezes
func TestLastWithdrawal(t *testing.T) {
	wrong := 0
	for range 10_000 {
		a := &Account{balance: 10}
		var accepted atomic.Int64
		var wg sync.WaitGroup
		start := make(chan struct{})
		for range 8 {
			wg.Go(func() {
				<-start
				if a.Withdraw(10) {
					accepted.Add(1)
				}
			})
		}
		close(start)
		wg.Wait()
		if accepted.Load() != 1 {
			wrong++
		}
	}
	check(t, "em dez mil contas com saldo para um saque só, quantas não aceitaram exatamente um", wrong, 0)
}
