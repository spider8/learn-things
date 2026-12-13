#!/bin/bash
names=("Ann Smith" Bruno)
names+=(Carla)
count() { echo "$#"; }
echo "$(count "${names[@]}") $(count ${names[@]}) $(count "${names[*]}") ${#names}"
