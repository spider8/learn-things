package main

import "sync"

func RodarTodas(tarefas []func()) {
	for i := 0; i < len(tarefas); i += 3 {
		var wg sync.WaitGroup
		for _, tarefa := range tarefas[i:min(i+3, len(tarefas))] {
			wg.Go(tarefa)
		}
		wg.Wait()
	}
}
