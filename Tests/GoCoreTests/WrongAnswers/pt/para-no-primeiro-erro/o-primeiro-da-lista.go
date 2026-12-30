package main

import (
	"context"
	"errors"
	"sync"
)

// Todas roda as tarefas ao mesmo tempo. O primeiro erro cancela as outras e é devolvido.
func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	ctx, cancelar := context.WithCancel(ctx)
	defer cancelar()
	erros := make([]error, len(tarefas))
	var wg sync.WaitGroup
	for i, tarefa := range tarefas {
		wg.Go(func() {
			erros[i] = tarefa(ctx)
			if erros[i] != nil {
				cancelar()
			}
		})
	}
	wg.Wait()
	for _, err := range erros {
		if err != nil && !errors.Is(err, context.Canceled) {
			return err
		}
	}
	return ctx.Err()
}
