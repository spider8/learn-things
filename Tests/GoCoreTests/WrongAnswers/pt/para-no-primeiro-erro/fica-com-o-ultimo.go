package main

import (
	"context"
	"sync"
)

func All(ctx context.Context, tasks []func(context.Context) error) error {
	ctx, cancel := context.WithCancel(ctx)
	defer cancel()

	var mu sync.Mutex
	var wg sync.WaitGroup
	var last error
	for _, task := range tasks {
		wg.Go(func() {
			if err := task(ctx); err != nil {
				mu.Lock()
				last = err
				mu.Unlock()
				cancel()
			}
		})
	}
	wg.Wait()
	return last
}
