package main

// RemoveAt returns the names without the one at position i. The slice it receives doesn't change.
func RemoveAt(names []string, i int) []string {
	var out []string
	for _, name := range names {
		if name != names[i] {
			out = append(out, name)
		}
	}
	return out
}
