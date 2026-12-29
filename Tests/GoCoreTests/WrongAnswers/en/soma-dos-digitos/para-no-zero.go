package main

func DigitSum(n int) int {
	if n%10 == 0 {
		return 0
	}
	return n%10 + DigitSum(n/10)
}
