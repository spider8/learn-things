package main

import (
	"context"
	"time"
)

func WithLimit(ctx context.Context, timeout time.Duration, task func(context.Context) error) error {
	limited, cancel := context.WithTimeout(ctx, timeout)
	cancel()
	return task(limited)
}
