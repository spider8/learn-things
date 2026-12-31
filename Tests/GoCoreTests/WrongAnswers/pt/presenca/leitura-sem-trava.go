package main

import "sync"

type Attendance struct {
	mu     sync.Mutex
	counts map[string]int
}

func NewAttendance() *Attendance {
	return &Attendance{counts: map[string]int{}}
}

func (a *Attendance) Mark(name string) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.counts[name]++
}

func (a *Attendance) Count(name string) int {
	return a.counts[name]
}
