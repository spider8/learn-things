package main

import (
	"context"
	"time"
)

// ComLimite chama tarefa com um contexto que vence em prazo e devolve o erro dela.
func ComLimite(ctx context.Context, prazo time.Duration, tarefa func(context.Context) error) error {
	limitado, cancelar := context.WithTimeout(ctx, prazo)
	defer cancelar()
	return tarefa(limitado)
}
