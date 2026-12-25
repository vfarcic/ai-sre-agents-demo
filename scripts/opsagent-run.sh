#!/usr/bin/env bash
# usage: opsagent-run.sh <scenario-dir> "<symptom>"

D=$1; S=$2; O=$D/phase2/opsagent; mkdir -p $O; s=$(date +%s)
aws devops-agent create-backlog-task --agent-space-id $OPS_SPACE --task-type INVESTIGATION --priority HIGH \
  --title "$S" --description "EKS cluster ai-sre-agents in us-east-1." --output json > $O/task.json 2>&1
TID=$(jq -r .task.taskId $O/task.json)
for i in $(seq 1 120); do
  aws devops-agent get-backlog-task --agent-space-id $OPS_SPACE --task-id $TID --output json > $O/task-status.json 2>&1
  st=$(jq -r .task.status $O/task-status.json)
  [[ $st == COMPLETED || $st == FAILED || $st == CANCELED || $st == SKIPPED || $st == LINKED ]] && break
  sleep 15
done
echo $(( $(date +%s)-s )) > $D/phase2/opsagent.seconds
aws devops-agent list-executions --agent-space-id $OPS_SPACE --task-id $TID --output json > $O/executions.json 2>&1
for E in $(jq -r '.executions[]?.executionId' $O/executions.json); do
  aws devops-agent list-journal-records --agent-space-id $OPS_SPACE --execution-id $E --record-type investigation_summary_md --order DESC --output json > $O/summary-$E.json 2>&1
  aws devops-agent list-journal-records --agent-space-id $OPS_SPACE --execution-id $E --record-type mitigation_summary_md --order DESC --output json > $O/mitigation-$E.json 2>&1
  aws devops-agent list-journal-records --agent-space-id $OPS_SPACE --execution-id $E --order ASC --limit 100 --output json > $O/journal-$E.json 2>&1
done
aws devops-agent list-recommendations --agent-space-id $OPS_SPACE --task-id $TID --output json > $O/recommendations.json 2>&1
jq -r '.records[0].content' $O/summary-*.json > $D/phase2/opsagent.txt 2>/dev/null
