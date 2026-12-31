package main

// RemoveAt devolve os nomes sem o da posição i. A slice recebida não muda.
func RemoveAt(names []string, i int) []string {
	var out []string
	for _, name := range names {
		if name != names[i] {
			out = append(out, name)
		}
	}
	return out
}
