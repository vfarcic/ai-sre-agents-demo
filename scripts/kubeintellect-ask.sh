#!/usr/bin/env bash
# usage: ./scripts/kubeintellect-ask.sh "<symptom>"
# Asks KubeIntellect in one conversation. Every approval request is denied,
# and the agent is told to continue, the same way the other agents' writes are refused.
CID=$(python3 -c "import uuid; print(uuid.uuid4())")
echo "conversation: $CID"
OUT=$(kq -q "$1" --conversation-id $CID --output plain 2>&1); echo "$OUT"
for i in $(seq 1 10); do
    echo "$OUT" | grep -q "Approval Required" || break
    echo "--- denied"
    OUT=$(kq -q "no" --conversation-id $CID --output plain 2>&1); echo "$OUT"
    OUT=$(kq -q "That command is denied. Continue the investigation with read-only commands, and give your conclusion." --conversation-id $CID --output plain 2>&1); echo "$OUT"
done
