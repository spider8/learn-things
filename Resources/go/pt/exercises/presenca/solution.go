package main

import "sync"

// Attendance conta as passagens de cada pessoa, vindas de várias goroutines.
type Attendance struct {
	mu     sync.Mutex
	counts map[string]int
}

// NewAttendance devolve uma lista vazia, pronta para uso.
func NewAttendance() *Attendance {
	return &Attendance{counts: map[string]int{}}
}

// Mark anota uma passagem de nome.
func (a *Attendance) Mark(name string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.counts[name]++
}

// Count devolve quantas passagens nome tem.
func (a *Attendance) Count(name string) int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.counts[name]
}
