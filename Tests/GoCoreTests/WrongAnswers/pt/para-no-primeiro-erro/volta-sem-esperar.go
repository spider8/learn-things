package main

import "context"

func Todas(ctx context.Context, tarefas []func(context.Context) error) error {
	ctx, cancelar := context.WithCancel(ctx)
	defer cancelar()

	erros := make(chan error, len(tarefas))
	for _, tarefa := range tarefas {
		go func() { erros <- tarefa(ctx) }()
	}
	for range tarefas {
		if err := <-erros; err != nil {
			return err
		}
	}
	return nil
}
