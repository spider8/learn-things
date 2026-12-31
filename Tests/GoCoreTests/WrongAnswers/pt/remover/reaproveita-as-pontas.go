package main

import "slices"

func RemoveAt(names []string, i int) []string {
	if i == 0 {
		return names[1:]
	}
	if i == len(names)-1 {
		return names[:i]
	}
	return slices.Concat(names[:i], names[i+1:])
}
