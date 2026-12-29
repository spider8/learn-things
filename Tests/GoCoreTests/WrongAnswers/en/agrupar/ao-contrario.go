package main

func Group[T any, K comparable](list []T, key func(T) K) map[K][]T {
	groups := map[K][]T{}
	for _, v := range list {
		k := key(v)
		groups[k] = append([]T{v}, groups[k]...)
	}
	return groups
}
