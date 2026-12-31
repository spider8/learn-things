#!/bin/bash
# Login e nota da prova final (a 4ª coluna), da maior para a menor.
sort -k4,4nr -k1,1 grades.txt | cut -d' ' -f1,4
