#!/bin/bash
# kubectl shows the crop

kubectl get greenhouses.farm.example north -n farm | awk 'NR == 1 {for (i = 1; i <= NF; i++) if ($i == "CROP") column = i} NR == 2 {found = column && $column == "tomato"} END {exit !found}'
