package main

import (
	"context"
	"time"
)

func ComLimite(ctx context.Context, prazo time.Duration, tarefa func(context.Context) error) error {
	limitado, _ := context.WithTimeout(ctx, prazo)
	return tarefa(limitado)
}
