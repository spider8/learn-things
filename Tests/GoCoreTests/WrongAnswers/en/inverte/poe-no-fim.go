package main

// Puts each rune at the end of the result, and the string comes out in the same order.
func Reverse(s string) string {
	result := ""
	for _, r := range s {
		result += string(r)
	}
	return result
}
