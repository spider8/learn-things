package main

import (
	"sync/atomic"
	"testing"
	"time"
)

// All of them run, and the function waits for the last one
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
	check(t, "tasks finished when the function returned", done.Load(), int64(20))
	RunAll(nil)
}

// The peak is three: no more, no less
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
	check(t, "the most tasks running together", peak.Load(), int64(3))
}

// A slow task takes up only one slot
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
	check(t, "the other eight finished while the first one was running", passed, true)
}
