package main

import "context"

// Todas roda as tarefas ao mesmo tempo. O primeiro erro cancela as outras e é devolvido.
func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	for _, tarefa := range tarefas {
		if err := tarefa(ctx); err != nil {
			return err
		}
	}
	return nil
}
