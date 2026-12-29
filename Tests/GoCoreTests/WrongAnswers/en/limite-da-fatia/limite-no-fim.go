package main

func Podium(names []string) []string {
	n := min(3, len(names))
	return names[:n:len(names)]
}
