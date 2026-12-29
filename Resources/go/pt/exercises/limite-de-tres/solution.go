package main

import "sync"

// RodarTodas executa as tarefas ao mesmo tempo, no máximo três juntas, e espera todas.
func RodarTodas(tarefas []func()) {
	vagas := make(chan struct{}, 3)
	var wg sync.WaitGroup
	for _, tarefa := range tarefas {
		wg.Go(func() {
			vagas <- struct{}{}
			defer func() { <-vagas }()
			tarefa()
		})
	}
	wg.Wait()
}
