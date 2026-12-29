package main

func RemoveAt(names []string, i int) []string {
	return append(names[:i], names[i+1:]...)
}
