package main

func DigitSum(n int) int {
	if n < 10 {
		return 1
	}
	return n%10 + DigitSum(n/10)
}
