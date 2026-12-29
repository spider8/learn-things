package main

import (
	"sync/atomic"
	"testing"
	"time"
)

// Todas rodam, e a função espera a última
func TestTodas(t *testing.T) {
	var feitas atomic.Int64
	tarefas := make([]func(), 20)
	for i := range tarefas {
		tarefas[i] = func() {
			time.Sleep(time.Millisecond)
			feitas.Add(1)
		}
	}
	RodarTodas(tarefas)
	confira(t, "tarefas terminadas quando a função voltou", feitas.Load(), int64(20))
	RodarTodas(nil)
}

// O pico é três: nem mais, nem menos
func TestPico(t *testing.T) {
	var rodando, pico atomic.Int64
	tarefas := make([]func(), 12)
	for i := range tarefas {
		tarefas[i] = func() {
			n := rodando.Add(1)
			for p := pico.Load(); n > p && !pico.CompareAndSwap(p, n); p = pico.Load() {
			}
			time.Sleep(20 * time.Millisecond)
			rodando.Add(-1)
		}
	}
	RodarTodas(tarefas)
	confira(t, "o máximo de tarefas rodando juntas", pico.Load(), int64(3))
}

// Uma tarefa demorada ocupa uma vaga só
func TestDemorada(t *testing.T) {
	outras := make(chan struct{}, 8)
	passaram := true
	tarefas := []func(){func() {
		prazo := time.After(time.Second)
		for range 8 {
			select {
			case <-outras:
			case <-prazo:
				passaram = false
				return
			}
		}
	}}
	for range 8 {
		tarefas = append(tarefas, func() { outras <- struct{}{} })
	}
	RodarTodas(tarefas)
	confira(t, "as outras oito acabaram enquanto a primeira rodava", passaram, true)
}
