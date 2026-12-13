package main

// Queue keeps items in order of arrival.
type Queue[T any] struct {
}

// Enqueue puts v at the end of the queue.
func (q *Queue[T]) Enqueue(v T) {
}

// Dequeue removes and returns the first item, or the zero value and false if the queue is empty.
func (q *Queue[T]) Dequeue() (T, bool) {
	var zero T
	return zero, false
}

// Len says how many items are in the queue.
func (q *Queue[T]) Len() int {
	return 0
}
