package main

import (
	"context"
	"time"
)

// WithLimit chama tarefa com um contexto que vence em prazo e devolve o erro dela.
func WithLimit(ctx context.Context, timeout time.Duration, task func(context.Context) error) error {
	limited, cancel := context.WithTimeout(ctx, timeout)
	if err := task(limited); err != nil {
		return err
	}
	cancel()
	return nil
}
