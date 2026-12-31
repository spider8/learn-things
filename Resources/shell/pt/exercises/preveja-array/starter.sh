#!/bin/bash
names=("Ana Souza" Bruno)
names+=(Carla)
count() { echo "$#"; }
echo "$(count "${names[@]}") $(count ${names[@]}) $(count "${names[*]}") ${#names}"
