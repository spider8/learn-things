package main

import (
	"context"
	"runtime"
	"testing"
	"time"
)

// The answer arrives before any cancellation
func TestAnswer(t *testing.T) {
	r, err := Query(context.Background(), func() string { return "found" })
	check(t, "the answer", r, "found")
	check(t, "the error", err, nil)
}

// The deadline comes halfway, and the function returns right after
func TestDeadline(t *testing.T) {
	ctx, cancel := context.WithTimeout(context.Background(), 20*time.Millisecond)
	defer cancel()
	start := time.Now()
	r, err := Query(ctx, func() string { time.Sleep(time.Second); return "late" })
	check(t, "the answer", r, "")
	check(t, "the error", err, context.DeadlineExceeded)
	check(t, "returned right after the deadline", time.Since(start) < 500*time.Millisecond, true)
}

// Someone cancels by hand
func TestCanceled(t *testing.T) {
	ctx, cancel := context.WithCancel(context.Background())
	release := make(chan struct{})
	defer close(release)
	time.AfterFunc(10*time.Millisecond, cancel)
	_, err := Query(ctx, func() string { <-release; return "late" })
	check(t, "the error", err, context.Canceled)
}

// No goroutine stays stuck after giving up
func TestNoLeak(t *testing.T) {
	before := runtime.NumGoroutine()
	release := make(chan struct{})
	for range 50 {
		ctx, cancel := context.WithCancel(context.Background())
		cancel()
		Query(ctx, func() string { <-release; return "late" })
	}
	close(release)
	left := 0
	for range 100 {
		if left = runtime.NumGoroutine() - before; left <= 0 {
			break
		}
		time.Sleep(5 * time.Millisecond)
	}
	check(t, "goroutines stuck after giving up 50 times", max(left, 0), 0)
}
