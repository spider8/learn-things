package main

func Collections(allocated, live, roots, gogc int) int {
	if gogc < 0 {
		return 0
	}
	target := live + (live+roots)*gogc/100
	return allocated / target
}
