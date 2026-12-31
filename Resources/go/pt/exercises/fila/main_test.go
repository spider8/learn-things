package main

import "testing"

// A ordem de chegada
func TestOrder(t *testing.T) {
	var q Queue[string]
	q.Enqueue("Ana")
	q.Enqueue("Bruno")
	q.Enqueue("Carla")
	check(t, "o tamanho com três", q.Len(), 3)
	v, ok := q.Dequeue()
	check(t, "a primeira a sair", v, "Ana")
	check(t, "o ok da primeira saída", ok, true)
	v, _ = q.Dequeue()
	check(t, "a segunda a sair", v, "Bruno")
	check(t, "o tamanho depois de duas saídas", q.Len(), 1)
}

// Fila vazia
func TestEmpty(t *testing.T) {
	var q Queue[int]
	v, ok := q.Dequeue()
	check(t, "Dequeue de uma fila vazia", v, 0)
	check(t, "o ok de uma fila vazia", ok, false)
}

// Esvaziar e encher de novo
func TestAgain(t *testing.T) {
	var q Queue[float64]
	q.Enqueue(1.5)
	q.Dequeue()
	q.Dequeue()
	q.Enqueue(2.5)
	v, ok := q.Dequeue()
	check(t, "o item depois de esvaziar", v, 2.5)
	check(t, "o ok", ok, true)
}
