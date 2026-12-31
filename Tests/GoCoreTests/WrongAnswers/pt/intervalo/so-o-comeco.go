package main

type Interval struct {
	Start int
	End   int
}

func (i Interval) Duration() int {
	return i.End - i.Start
}

// Só confere se o outro começa dentro deste: esquece o caso em que o outro começa antes.
func (i Interval) Overlaps(other Interval) bool {
	return other.Start >= i.Start && other.Start < i.End
}
