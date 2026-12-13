#!/bin/bash
# Join averages.txt and names.txt on the login: login, average and name.
join <(sort averages.txt) <(sort names.txt)
