// Make it compile: the loop declares a variable it doesn't use.

package main

// Spaces counts how many spaces the string has.
func Spaces(s string) int {
	n := 0
	for i, r := range s {
		if r == ' ' {
			n++
		}
	}
	return n
}
