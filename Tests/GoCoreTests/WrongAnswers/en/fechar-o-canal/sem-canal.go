package main

func Squares(n int) []int {
	var list []int
	for i := 1; i <= n; i++ {
		list = append(list, i*i)
	}
	return list
}
