#!/bin/bash
# Junta averages.txt e names.txt pelo login: login, média e nome.
join <(sort averages.txt) <(sort names.txt)
