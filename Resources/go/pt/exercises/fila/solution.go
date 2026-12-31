package main

// Queue guarda itens na ordem de chegada.
type Queue[T any] struct {
	items []T
}

// Enqueue põe v no fim da fila.
func (q *Queue[T]) Enqueue(v T) {
	q.items = append(q.items, v)
}

// Dequeue tira e devolve o primeiro item, ou o valor zero e false se a fila está vazia.
func (q *Queue[T]) Dequeue() (T, bool) {
	if len(q.items) == 0 {
		var zero T
		return zero, false
	}
	first := q.items[0]
	q.items = q.items[1:]
	return first, true
}

// Len diz quantos itens há na fila.
func (q *Queue[T]) Len() int {
	return len(q.items)
}
