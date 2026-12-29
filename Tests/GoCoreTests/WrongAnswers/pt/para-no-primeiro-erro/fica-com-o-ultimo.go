package main

import (
	"context"
	"sync"
)

func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	ctx, cancelar := context.WithCancel(ctx)
	defer cancelar()

	var mu sync.Mutex
	var wg sync.WaitGroup
	var ultimo error
	for _, tarefa := range tarefas {
		wg.Go(func() {
			if err := tarefa(ctx); err != nil {
				mu.Lock()
				ultimo = err
				mu.Unlock()
				cancelar()
			}
		})
	}
	wg.Wait()
	return ultimo
}
