package main

import (
	"context"
	"time"
)

// WithLimit calls task with a context that expires after timeout and returns its error.
func WithLimit(ctx context.Context, timeout time.Duration, task func(context.Context) error) error {
	limited, cancel := context.WithTimeout(ctx, timeout)
	if err := task(limited); err != nil {
		return err
	}
	cancel()
	return nil
}
