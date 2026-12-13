package main

import "sync"

// Attendance counts each person's passes, coming from several goroutines.
type Attendance struct {
	mu     sync.Mutex
	counts map[string]int
}

// NewAttendance returns an empty list, ready to use.
func NewAttendance() *Attendance {
	return &Attendance{counts: map[string]int{}}
}

// Mark records one pass by name.
func (a *Attendance) Mark(name string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.counts[name]++
}

// Count returns how many passes name has.
func (a *Attendance) Count(name string) int {
	a.mu.Lock()
	defer a.mu.Unlock()
	return a.counts[name]
}
