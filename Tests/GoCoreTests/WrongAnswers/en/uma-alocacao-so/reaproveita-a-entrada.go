package main

func Squares(numbers []int) []int {
	for i, n := range numbers {
		numbers[i] = n * n
	}
	return numbers
}
