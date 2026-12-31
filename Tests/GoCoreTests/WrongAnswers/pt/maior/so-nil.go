package main

func Largest(v []int) (int, bool) {
	if v == nil {
		return 0, false
	}
	largest := v[0]
	for _, n := range v {
		if n > largest {
			largest = n
		}
	}
	return largest, true
}
