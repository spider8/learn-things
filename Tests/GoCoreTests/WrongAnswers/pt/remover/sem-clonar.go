package main

import "slices"

func RemoveAt(names []string, i int) []string {
	return slices.Delete(names, i, i+1)
}
