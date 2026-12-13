package main

import "testing"

// Order of arrival
func TestOrder(t *testing.T) {
	var q Queue[string]
	q.Enqueue("Ana")
	q.Enqueue("Bruno")
	q.Enqueue("Carla")
	check(t, "the length with three", q.Len(), 3)
	v, ok := q.Dequeue()
	check(t, "the first one out", v, "Ana")
	check(t, "the ok of the first Dequeue", ok, true)
	v, _ = q.Dequeue()
	check(t, "the second one out", v, "Bruno")
	check(t, "the length after two Dequeues", q.Len(), 1)
}

// Empty queue
func TestEmpty(t *testing.T) {
	var q Queue[int]
	v, ok := q.Dequeue()
	check(t, "Dequeue from an empty queue", v, 0)
	check(t, "the ok of an empty queue", ok, false)
}

// Empty it and fill it again
func TestAgain(t *testing.T) {
	var q Queue[float64]
	q.Enqueue(1.5)
	q.Dequeue()
	q.Dequeue()
	q.Enqueue(2.5)
	v, ok := q.Dequeue()
	check(t, "the item after emptying", v, 2.5)
	check(t, "the ok", ok, true)
}
