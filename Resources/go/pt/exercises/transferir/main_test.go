package main

import (
	"sync"
	"testing"
	"time"
)

// terminou espera o grupo, mas não para sempre.
func terminou(wg *sync.WaitGroup) bool {
	fim := make(chan struct{})
	go func() { wg.Wait(); close(fim) }()
	select {
	case <-fim:
		return true
	case <-time.After(2 * time.Second):
		return false
	}
}

// Uma transferência de cada vez
func TestSimples(t *testing.T) {
	a, b := &Conta{numero: 1, saldo: 100}, &Conta{numero: 2, saldo: 10}
	confira(t, "Transferir(a, b, 30) com 100 em a", Transferir(a, b, 30), true)
	confira(t, "saldos depois", []int{a.saldo, b.saldo}, []int{70, 40})
	confira(t, "Transferir(b, a, 41) com 40 em b", Transferir(b, a, 41), false)
	confira(t, "Transferir(b, a, 40) com 40 em b", Transferir(b, a, 40), true)
	confira(t, "saldos no fim", []int{a.saldo, b.saldo}, []int{110, 0})
}

// Milhares de transferências opostas ao mesmo tempo
func TestSentidosOpostos(t *testing.T) {
	a, b := &Conta{numero: 1, saldo: 1000}, &Conta{numero: 2, saldo: 1000}
	var wg sync.WaitGroup
	for range 4 {
		wg.Go(func() {
			for range 3000 {
				Transferir(a, b, 1)
			}
		})
		wg.Go(func() {
			for range 3000 {
				Transferir(b, a, 1)
			}
		})
	}
	if !terminou(&wg) {
		t.Fatal("as transferências ficaram presas: ninguém terminou em 2 segundos")
	}
	confira(t, "a soma das duas contas", a.saldo+b.saldo, 2000)
}

// O dinheiro nunca some no meio do caminho
func TestSemDinheiroNoCaminho(t *testing.T) {
	a, b := &Conta{numero: 1, saldo: 100}, &Conta{numero: 2, saldo: 100}
	var wg sync.WaitGroup
	wg.Go(func() {
		for range 5000 {
			Transferir(a, b, 1)
			Transferir(b, a, 1)
		}
	})
	erradas := 0
	wg.Go(func() {
		for range 5000 {
			a.mu.Lock()
			b.mu.Lock()
			if a.saldo+b.saldo != 200 {
				erradas++
			}
			b.mu.Unlock()
			a.mu.Unlock()
		}
	})
	if !terminou(&wg) {
		t.Fatal("quem somava os saldos ficou preso com a transferência")
	}
	confira(t, "vezes em que a soma não deu 200", erradas, 0)
}
