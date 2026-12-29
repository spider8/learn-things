package main

func Repeated(items []string) []string {
	times := map[string]int{}
	for _, item := range items {
		times[item]++
	}
	var repeated []string
	for item, n := range times {
		if n > 1 {
			repeated = append(repeated, item)
		}
	}
	return repeated
}
