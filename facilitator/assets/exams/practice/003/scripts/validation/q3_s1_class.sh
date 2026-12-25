#!/bin/bash
# RuntimeClass gvisor uses the handler runsc

[ "$(kubectl get runtimeclass gvisor -o jsonpath='{.handler}')" = "runsc" ]
