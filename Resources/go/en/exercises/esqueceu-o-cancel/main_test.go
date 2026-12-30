package main

import (
	"context"
	"errors"
	"testing"
	"time"
)

// The task's error comes back, and its context has a deadline
func TestTask(t *testing.T) {
	failure := errors.New("disk full")
	hasDeadline := false
	err := WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		_, hasDeadline = ctx.Deadline()
		return failure
	})
	check(t, "the task's error", err, failure)
	check(t, "the task got a context with a deadline", hasDeadline, true)
}

// During the task, the context is still valid
func TestDuring(t *testing.T) {
	var during error
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		during = ctx.Err()
		return nil
	})
	check(t, "ctx.Err() inside the task", during, nil)
}

// After it returns, the context is canceled
func TestAfter(t *testing.T) {
	var kept context.Context
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		kept = ctx
		return nil
	})
	check(t, "ctx.Err() after WithLimit returned", kept.Err(), context.Canceled)
}

// A task that fails leaves the context canceled too
func TestAfterFailure(t *testing.T) {
	var kept context.Context
	WithLimit(context.Background(), time.Hour, func(ctx context.Context) error {
		kept = ctx
		return errors.New("disk full")
	})
	check(t, "ctx.Err() after the failure", kept.Err(), context.Canceled)
}
