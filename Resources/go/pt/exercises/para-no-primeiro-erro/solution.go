package main

import (
	"context"
	"sync"
)

// Todas roda as tarefas ao mesmo tempo. O primeiro erro cancela as outras e é devolvido.
func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	ctx, cancelar := context.WithCancel(ctx)
	defer cancelar()

	var wg sync.WaitGroup
	var uma sync.Once
	var primeiro error
	for _, tarefa := range tarefas {
		wg.Go(func() {
			if err := tarefa(ctx); err != nil {
				uma.Do(func() {
					primeiro = err
					cancelar()
				})
			}
		})
	}
	wg.Wait()
	return primeiro
}
