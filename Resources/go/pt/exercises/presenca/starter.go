package main

// Attendance conta as passagens de cada pessoa, vindas de várias goroutines.
type Attendance struct {
}

// NewAttendance devolve uma lista vazia, pronta para uso.
func NewAttendance() *Attendance {
	return &Attendance{}
}

// Mark anota uma passagem de nome.
func (a *Attendance) Mark(name string) {
}

// Count devolve quantas passagens nome tem.
func (a *Attendance) Count(name string) int {
	return 0
}
