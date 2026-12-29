package main

import (
	"context"
	"sync"
)

func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	var wg sync.WaitGroup
	var uma sync.Once
	var primeiro error
	for _, tarefa := range tarefas {
		wg.Go(func() {
			if err := tarefa(ctx); err != nil {
				uma.Do(func() { primeiro = err })
			}
		})
	}
	wg.Wait()
	return primeiro
}
