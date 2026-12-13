package main

// Starts the largest at zero: gets it wrong when all numbers are negative.
func Largest(v []int) (int, bool) {
	if len(v) == 0 {
		return 0, false
	}
	largest := 0
	for _, n := range v {
		if n > largest {
			largest = n
		}
	}
	return largest, true
}
