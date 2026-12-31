package main

// Collections diz quantas vezes o coletor roda enquanto o programa aloca. Tudo em MB.
func Collections(allocated, live, roots, gogc int) int {
	if gogc == -1 {
		return 0
	}
	room := (live + roots) * gogc / 100
	return allocated / room
}
