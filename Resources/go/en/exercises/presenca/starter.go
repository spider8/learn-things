package main

// Attendance counts each person's passes, coming from several goroutines.
type Attendance struct {
}

// NewAttendance returns an empty list, ready to use.
func NewAttendance() *Attendance {
	return &Attendance{}
}

// Mark records one pass by name.
func (a *Attendance) Mark(name string) {
}

// Count returns how many passes name has.
func (a *Attendance) Count(name string) int {
	return 0
}
