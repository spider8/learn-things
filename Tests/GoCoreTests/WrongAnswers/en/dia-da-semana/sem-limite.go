package main

type Day int

const (
	Sunday Day = iota
	Monday
	Tuesday
	Wednesday
	Thursday
	Friday
	Saturday
)

var names = []string{"sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"}

// Doesn't check the range: Day(9) is a panic.
func (d Day) String() string {
	return names[d]
}
