#!/bin/bash
# north grows tomatoes at 22 degrees

[ "$(kubectl get greenhouses.farm.example north -n farm -o jsonpath='{.spec.crop} {.spec.temperature}')" = "tomato 22" ]
