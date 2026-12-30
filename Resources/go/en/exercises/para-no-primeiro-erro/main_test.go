package main

import (
	"context"
	"errors"
	"sync/atomic"
	"testing"
	"time"
)

var errFailed = errors.New("failed")

// obedient waits for the signal to stop, for at most one second.
func obedient(stopped *atomic.Int64) func(context.Context) error {
	return func(ctx context.Context) error {
		defer stopped.Add(1)
		select {
		case <-ctx.Done():
			time.Sleep(20 * time.Millisecond) // tidies up before leaving
			return ctx.Err()
		case <-time.After(time.Second):
			return nil
		}
	}
}

// None of them fails
func TestNoError(t *testing.T) {
	var done atomic.Int64
	task := func(context.Context) error { done.Add(1); return nil }
	check(t, "the error", All(context.Background(), []func(context.Context) error{task, task, task}), nil)
	check(t, "tasks done", done.Load(), int64(3))
	check(t, "the error with no tasks at all", All(context.Background(), nil), nil)
}

// One fails, and the others stop
func TestFirstError(t *testing.T) {
	var stopped atomic.Int64
	fails := func(context.Context) error { time.Sleep(10 * time.Millisecond); return errFailed }
	start := time.Now()
	err := All(context.Background(), []func(context.Context) error{obedient(&stopped), fails, obedient(&stopped)})
	check(t, "the returned error", err, errFailed)
	check(t, "returned without waiting the whole second", time.Since(start) < 500*time.Millisecond, true)
	check(t, "the others had stopped by the time the function returned", stopped.Load(), int64(2))
}

// The caller can cancel too
func TestCanceledFromOutside(t *testing.T) {
	var stopped atomic.Int64
	ctx, cancel := context.WithCancel(context.Background())
	time.AfterFunc(10*time.Millisecond, cancel)
	err := All(ctx, []func(context.Context) error{obedient(&stopped), obedient(&stopped)})
	check(t, "the returned error", err, context.Canceled)
}

// Finishing without an error does not cancel the others
func TestSuccessDoesNotCancel(t *testing.T) {
	good := func(context.Context) error { return nil }
	failsLater := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(30 * time.Millisecond):
			return errFailed
		}
	}
	check(t, "the returned error", All(context.Background(), []func(context.Context) error{good, failsLater}), errFailed)
}

// Two real failures: the one that happened first counts, and not the first in the list
func TestTwoFailures(t *testing.T) {
	failsWhenTold := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return errors.New("stopped halfway")
		case <-time.After(time.Second):
			return nil
		}
	}
	fails := func(context.Context) error { return errFailed }
	err := All(context.Background(), []func(context.Context) error{failsWhenTold, fails})
	check(t, "the returned error", err, errFailed)
}
