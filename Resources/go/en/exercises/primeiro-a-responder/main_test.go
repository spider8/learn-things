package main

import (
	"testing"
	"time"
)

func after(delay time.Duration, text string) <-chan string {
	c := make(chan string, 1)
	go func() {
		time.Sleep(delay)
		c <- text
	}()
	return c
}

// The answer arrives before the deadline
func TestInTime(t *testing.T) {
	start := time.Now()
	r, ok := WithTimeout(after(10*time.Millisecond, "ready"), 500*time.Millisecond)
	check(t, "the answer", r, "ready")
	check(t, "arrived in time", ok, true)
	check(t, "returned without waiting out the whole timeout", time.Since(start) < 250*time.Millisecond, true)
}

// The time runs out first
func TestLate(t *testing.T) {
	r, ok := WithTimeout(after(time.Second, "too late"), 20*time.Millisecond)
	check(t, "the answer", r, "")
	check(t, "arrived in time", ok, false)
}

// A channel that never answers
func TestNever(t *testing.T) {
	_, ok := WithTimeout(make(chan string), 20*time.Millisecond)
	check(t, "arrived in time", ok, false)
}
