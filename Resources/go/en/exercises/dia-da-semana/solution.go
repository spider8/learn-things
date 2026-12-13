package main

import "fmt"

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

var names = []string{"sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"}

// String returns the name of the day, or Day(n) for a value outside the list.
func (d Day) String() string {
	if d < 0 || int(d) >= len(names) {
		return fmt.Sprintf("Day(%d)", int(d))
	}
	return names[d]
}
