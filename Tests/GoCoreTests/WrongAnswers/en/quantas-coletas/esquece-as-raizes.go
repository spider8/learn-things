package main

func Collections(allocated, live, roots, gogc int) int {
	if gogc < 0 {
		return 0
	}
	return allocated / (live * gogc / 100)
}
