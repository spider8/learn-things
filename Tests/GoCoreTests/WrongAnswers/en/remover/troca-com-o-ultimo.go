package main

import "slices"

func RemoveAt(names []string, i int) []string {
	copied := slices.Clone(names)
	copied[i] = copied[len(copied)-1]
	return copied[:len(copied)-1]
}
