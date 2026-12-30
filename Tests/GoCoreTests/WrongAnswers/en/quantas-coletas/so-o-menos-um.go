package main

// Collections says how many times the collector runs while the program allocates. All in MB.
func Collections(allocated, live, roots, gogc int) int {
	if gogc == -1 {
		return 0
	}
	room := (live + roots) * gogc / 100
	return allocated / room
}
