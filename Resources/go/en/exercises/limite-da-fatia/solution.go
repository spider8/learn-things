package main

// Podium returns the first three of the ranking, or everyone if there are fewer.
func Podium(names []string) []string {
	n := min(3, len(names))
	return names[:n:n]
}
