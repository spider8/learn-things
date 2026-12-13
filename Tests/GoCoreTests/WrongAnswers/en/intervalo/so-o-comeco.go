package main

type Interval struct {
	Start int
	End   int
}

func (i Interval) Duration() int {
	return i.End - i.Start
}

// Only checks whether the other starts inside this one: forgets the case where the other starts first.
func (i Interval) Overlaps(other Interval) bool {
	return other.Start >= i.Start && other.Start < i.End
}
