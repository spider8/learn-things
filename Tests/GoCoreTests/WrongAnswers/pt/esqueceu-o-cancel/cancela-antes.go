package main

import (
	"context"
	"time"
)

func ComLimite(ctx context.Context, prazo time.Duration, tarefa func(context.Context) error) error {
	limitado, cancelar := context.WithTimeout(ctx, prazo)
	cancelar()
	return tarefa(limitado)
}
