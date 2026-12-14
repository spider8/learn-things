package main

// Interval is a stretch of the day in minutes since midnight, from Start to End (not including End).
type Interval struct {
	Start int
	End   int
}

// Duration returns how many minutes the interval has.
func (i Interval) Duration() int {
	return i.End - i.Start
}

// Overlaps says whether the two intervals have any minute in common.
func (i Interval) Overlaps(other Interval) bool {
	return max(i.Start, other.Start) < min(i.End, other.End)
}
