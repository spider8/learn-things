package main

import (
	"sync"
	"sync/atomic"
)

type Attendance struct {
	m sync.Map
}

func NewAttendance() *Attendance {
	return &Attendance{}
}

func (p *Attendance) Mark(name string) {
	v, _ := p.m.LoadOrStore(name, new(atomic.Int64))
	v.(*atomic.Int64).Add(1)
}

func (p *Attendance) Count(name string) int {
	v, ok := p.m.Load(name)
	if !ok {
		return 0
	}
	return int(v.(*atomic.Int64).Load())
}
