package main

// Day is a day of the week.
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

// String returns the name of the day, or Day(n) for a value outside the list.
func (d Day) String() string {
	return ""
}
