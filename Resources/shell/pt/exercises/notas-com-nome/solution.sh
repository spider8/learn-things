#!/bin/bash
# Junta medias.txt e nomes.txt pelo login: login, média e nome.
join <(sort medias.txt) <(sort nomes.txt)
