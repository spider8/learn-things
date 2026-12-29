package main

func Podium(names []string) []string {
	if len(names) < 3 {
		return names
	}
	return names[:3:3]
}
