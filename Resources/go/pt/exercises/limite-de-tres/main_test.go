package main

import (
	"sync/atomic"
	"testing"
	"time"
)

// Todas rodam, e a função espera a última
func TestAll(t *testing.T) {
	var done atomic.Int64
	tasks := make([]func(), 20)
	for i := range tasks {
		tasks[i] = func() {
			time.Sleep(time.Millisecond)
			done.Add(1)
		}
	}
	RunAll(tasks)
	check(t, "tarefas terminadas quando a função voltou", done.Load(), int64(20))
	RunAll(nil)
}

// O pico é três: nem mais, nem menos
func TestPeak(t *testing.T) {
	var running, peak atomic.Int64
	tasks := make([]func(), 12)
	for i := range tasks {
		tasks[i] = func() {
			n := running.Add(1)
			for p := peak.Load(); n > p && !peak.CompareAndSwap(p, n); p = peak.Load() {
			}
			time.Sleep(20 * time.Millisecond)
			running.Add(-1)
		}
	}
	RunAll(tasks)
	check(t, "o máximo de tarefas rodando juntas", peak.Load(), int64(3))
}

// Uma tarefa demorada ocupa uma vaga só
func TestSlow(t *testing.T) {
	others := make(chan struct{}, 8)
	passed := true
	tasks := []func(){func() {
		deadline := time.After(time.Second)
		for range 8 {
			select {
			case <-others:
			case <-deadline:
				passed = false
				return
			}
		}
	}}
	for range 8 {
		tasks = append(tasks, func() { others <- struct{}{} })
	}
	RunAll(tasks)
	check(t, "as outras oito acabaram enquanto a primeira rodava", passed, true)
}
