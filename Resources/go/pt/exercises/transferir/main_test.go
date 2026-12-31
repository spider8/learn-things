package main

import (
	"sync"
	"testing"
	"time"
)

// finished espera o grupo, mas não para sempre.
func finished(wg *sync.WaitGroup) bool {
	done := make(chan struct{})
	go func() { wg.Wait(); close(done) }()
	select {
	case <-done:
		return true
	case <-time.After(2 * time.Second):
		return false
	}
}

// Uma transferência de cada vez
func TestSimple(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 10}
	check(t, "Transfer(a, b, 30) com 100 em a", Transfer(a, b, 30), true)
	check(t, "saldos depois", []int{a.balance, b.balance}, []int{70, 40})
	check(t, "Transfer(b, a, 41) com 40 em b", Transfer(b, a, 41), false)
	check(t, "Transfer(b, a, 40) com 40 em b", Transfer(b, a, 40), true)
	check(t, "saldos no fim", []int{a.balance, b.balance}, []int{110, 0})
}

// Milhares de transferências opostas ao mesmo tempo
func TestOppositeDirections(t *testing.T) {
	a, b := &Account{number: 1, balance: 1000}, &Account{number: 2, balance: 1000}
	var wg sync.WaitGroup
	for range 4 {
		wg.Go(func() {
			for range 3000 {
				Transfer(a, b, 1)
			}
		})
		wg.Go(func() {
			for range 3000 {
				Transfer(b, a, 1)
			}
		})
	}
	if !finished(&wg) {
		t.Fatal("as transferências ficaram presas: ninguém terminou em 2 segundos")
	}
	check(t, "a soma das duas contas", a.balance+b.balance, 2000)
}

// O dinheiro nunca some no meio do caminho
func TestNoMoneyInTransit(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 100}
	var wg sync.WaitGroup
	wg.Go(func() {
		for range 5000 {
			Transfer(a, b, 1)
			Transfer(b, a, 1)
		}
	})
	wrong := 0
	wg.Go(func() {
		for range 5000 {
			a.mu.Lock()
			b.mu.Lock()
			if a.balance+b.balance != 200 {
				wrong++
			}
			b.mu.Unlock()
			a.mu.Unlock()
		}
	})
	if !finished(&wg) {
		t.Fatal("quem somava os saldos ficou preso com a transferência")
	}
	check(t, "vezes em que a soma não deu 200", wrong, 0)
}

// Três contas: cada transferência segura as duas dela até o fim
func TestThreeAccounts(t *testing.T) {
	accounts := []*Account{{number: 1, balance: 1000}, {number: 2, balance: 1000}, {number: 3, balance: 1000}}
	var wg sync.WaitGroup
	for i := range accounts {
		for j := range accounts {
			if i != j {
				wg.Go(func() {
					for range 100_000 {
						Transfer(accounts[i], accounts[j], 1)
					}
				})
			}
		}
	}
	if !finished(&wg) {
		t.Fatal("as transferências ficaram presas: ninguém terminou em 2 segundos")
	}
	check(t, "a soma das três contas", accounts[0].balance+accounts[1].balance+accounts[2].balance, 3000)
}

// A de menor número é travada primeiro
func TestLockOrder(t *testing.T) {
	a, b := &Account{number: 1, balance: 100}, &Account{number: 2, balance: 100}
	a.mu.Lock()
	var wg sync.WaitGroup
	wg.Go(func() { Transfer(b, a, 1) })
	time.Sleep(20 * time.Millisecond)
	free := b.mu.TryLock()
	if free {
		b.mu.Unlock()
	}
	a.mu.Unlock()
	check(t, "a conta 2 livre enquanto Transfer(b, a, 1) espera pela conta 1", free, true)
	check(t, "a transferência terminou", finished(&wg), true)
}
