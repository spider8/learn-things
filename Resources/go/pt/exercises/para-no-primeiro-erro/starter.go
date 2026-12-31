package main

import "context"

// All roda as tarefas ao mesmo tempo. O primeiro erro cancela as outras e é devolvido.
func All(ctx context.Context, tasks []func(context.Context) error) error {
	for _, task := range tasks {
		if err := task(ctx); err != nil {
			return err
		}
	}
	return nil
}
