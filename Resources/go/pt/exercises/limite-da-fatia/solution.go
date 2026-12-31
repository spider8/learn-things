package main

// Podium devolve os três primeiros da classificação, ou todos, se houver menos.
func Podium(names []string) []string {
	n := min(3, len(names))
	return names[:n:n]
}
