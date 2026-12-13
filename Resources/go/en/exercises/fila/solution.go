package main

// Queue keeps items in order of arrival.
type Queue[T any] struct {
	items []T
}

// Enqueue puts v at the end of the queue.
func (q *Queue[T]) Enqueue(v T) {
	q.items = append(q.items, v)
}

// Dequeue removes and returns the first item, or the zero value and false if the queue is empty.
func (q *Queue[T]) Dequeue() (T, bool) {
	if len(q.items) == 0 {
		var zero T
		return zero, false
	}
	first := q.items[0]
	q.items = q.items[1:]
	return first, true
}

// Len says how many items are in the queue.
func (q *Queue[T]) Len() int {
	return len(q.items)
}
