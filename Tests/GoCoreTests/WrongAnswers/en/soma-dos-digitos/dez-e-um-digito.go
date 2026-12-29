package main

// DigitSum adds up the digits of n: 1984 gives 22.
func DigitSum(n int) int {
	if n <= 10 {
		return n
	}
	return n%10 + DigitSum(n/10)
}
