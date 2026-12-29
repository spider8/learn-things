package main

import "sync"

func RodarTodas(tarefas []func()) {
	var wg sync.WaitGroup
	for _, tarefa := range tarefas {
		wg.Go(tarefa)
	}
	wg.Wait()
}
