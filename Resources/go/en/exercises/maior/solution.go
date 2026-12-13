package main

// Largest returns the largest number in v and true, or 0 and false if v is empty.
func Largest(v []int) (int, bool) {
	if len(v) == 0 {
		return 0, false
	}
	largest := v[0]
	for _, n := range v[1:] {
		if n > largest {
			largest = n
		}
	}
	return largest, true
}
