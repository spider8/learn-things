package main

// Reverse returns the string with its letters in the opposite order.
func Reverse(s string) string {
	result := ""
	for _, r := range s {
		result = string(r) + result
	}
	return result
}
