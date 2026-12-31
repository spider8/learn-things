package main

import (
	"context"
	"time"
)

func WithLimit(ctx context.Context, timeout time.Duration, task func(context.Context) error) error {
	limited, _ := context.WithTimeout(ctx, timeout)
	return task(limited)
}
