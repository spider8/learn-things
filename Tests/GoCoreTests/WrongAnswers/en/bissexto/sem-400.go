package main

// Forgets the exception to the exception: 2000 comes out as not a leap year.
func IsLeap(year int) bool {
	return year%4 == 0 && year%100 != 0
}
