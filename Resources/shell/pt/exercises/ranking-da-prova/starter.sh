#!/bin/bash
# Login e nota da prova final (a 4ª coluna), da maior para a menor.
sort -r -k4 grades.txt | cut -d' ' -f1,4
