package main

// DigitSum soma os dígitos de n: 1984 dá 22.
func DigitSum(n int) int {
	if n <= 10 {
		return n
	}
	return n%10 + DigitSum(n/10)
}
