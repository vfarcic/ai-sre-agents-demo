#!/usr/bin/env bash
# usage: ./scripts/kagent-ask.sh "<symptom>"
# Asks kagent's sre agent in a new session. Every approval request is rejected,
# and the agent is told to continue, the same way the other agents' writes are refused.
SID=$(kagent agent session create --agent sre --output-format json | jq -r .session.id)
echo "session: $SID"
OUT=$(kagent agent invoke --session $SID --task "$1" --timeout 15m 2>&1); echo "$OUT"
for i in $(seq 1 10); do
    echo "$OUT" | grep -q "Input required" || break
    echo "--- rejected"
    OUT=$(kagent agent invoke --session $SID --task "Rejected. You may not run that tool. Continue the investigation with the tools you can use without approval, and give your conclusion." --timeout 15m 2>&1); echo "$OUT"
done
