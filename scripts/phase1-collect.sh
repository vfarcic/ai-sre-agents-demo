#!/usr/bin/env bash
# usage: ./scripts/phase1-collect.sh <dir>   (what the in-cluster watchers saw)
./scripts/port-forwards.sh
D=$1; mkdir -p $D/phase1
kubectl get results.core.k8sgpt.ai --all-namespaces --output yaml > $D/phase1/k8sgpt-results.yaml 2>&1
kubectl --namespace holmes get scheduledhealthcheck apps-health --output yaml > $D/phase1/holmes-scheduled.yaml 2>&1
kubectl --namespace apps get triggeredhealthcheck apps-rollouts --output yaml > $D/phase1/holmes-triggered.yaml 2>&1
kubectl get healthchecks.holmesgpt.dev --all-namespaces --output yaml > $D/phase1/holmes-healthchecks.yaml 2>&1
kq findings > $D/phase1/kubeintellect-findings.txt 2>&1
kq digest > $D/phase1/kubeintellect-digest.txt 2>&1
date -u +%FT%TZ > $D/phase1/collected-at
