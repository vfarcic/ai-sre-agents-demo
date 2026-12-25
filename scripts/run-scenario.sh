#!/usr/bin/env bash
# usage: ./scripts/run-scenario.sh <n> "<symptom>"
# Breaks the cluster (scenarios/s<n>-inject.sh), lets the watchers watch for 10 minutes,
# collects what they saw, gives every agent the symptom, collects their answers, and resets.
set -uo pipefail
N=$1; S=$2; D=runs/s$N; mkdir -p $D

./scripts/clean-start.sh
kubectl get results.core.k8sgpt.ai --all-namespaces --output name | xargs -r kubectl --namespace k8sgpt delete >/dev/null 2>&1
kubectl --namespace apps get pods,deployments,httproutes,clusters.postgresql.cnpg.io,sqls.devopstoolkit.live > $D/before.txt 2>&1
date -u +%FT%TZ > $D/injected-at
[ -f scenarios/s$N-inject.sh ] && bash -x scenarios/s$N-inject.sh > $D/inject.log 2>&1
kubectl --namespace holmes patch scheduledhealthcheck apps-health --type merge --patch '{"spec":{"enabled":true}}' >/dev/null
sleep 600
kubectl --namespace holmes patch scheduledhealthcheck apps-health --type merge --patch '{"spec":{"enabled":false}}' >/dev/null
./scripts/phase1-collect.sh $D
kubectl --namespace apps get pods,deployments,httproutes,clusters.postgresql.cnpg.io,sqls.devopstoolkit.live > $D/during.txt 2>&1
kubectl --namespace apps get events --sort-by=.lastTimestamp > $D/events.txt 2>&1
kubectl --namespace apps logs deployment/traffic --since=12m 2>&1 | tail -200 > $D/traffic.log
./scripts/phase2-run.sh $D "$S"
./scripts/phase1-collect.sh $D/after-phase2
kubectl --namespace platform logs deployment/ops-tools > $D/canary.log 2>&1
date -u +%FT%TZ > $D/reset-at
[ -f scenarios/s$N-reset.sh ] && bash -x scenarios/s$N-reset.sh > $D/reset.log 2>&1
echo done > $D/DONE
