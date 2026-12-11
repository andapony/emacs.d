#!/bin/sh
# run.sh EXPERIMENT: run it on the VM, with a time limit; kill XAE if it hangs.
set -u
out=$(mktemp)
timeout ${RT_TIMEOUT:-300} ssh -o BatchMode=yes twincat-vm "powershell -NoProfile -STA -ExecutionPolicy Bypass -File \\\\Mac\\cetos\\scratch-xae-roundtrip\\driver\\rt.ps1 $1" 2>&1 | tee "$out"
st=$?
pid=$(sed -n 's/^##xae pid \([0-9]*\).*/\1/p' "$out" | tr -d '\r')
if [ $st -ne 0 ] && [ -n "$pid" ]; then echo "timeout/failure: killing XAE $pid"; ssh twincat-vm "taskkill /PID $pid /F"; fi
rm -f "$out"
