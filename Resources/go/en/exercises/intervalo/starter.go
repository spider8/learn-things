package main

// Interval is a stretch of the day in minutes since midnight, from Start to End (not including End).
type Interval struct {
	Start int
	End   int
}

// Duration returns how many minutes the interval has.
func (i Interval) Duration() int {
	return 0
}

// Overlaps says whether the two intervals have any minute in common.
func (i Interval) Overlaps(other Interval) bool {
	return false
}
