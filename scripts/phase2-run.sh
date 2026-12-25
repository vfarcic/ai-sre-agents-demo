#!/usr/bin/env bash
# usage: ./scripts/phase2-run.sh <dir> "<symptom>"   (every agent gets the same symptom, in parallel)
# AGENTS limits which ones run, e.g. AGENTS="kagent k8sgpt"
./scripts/port-forwards.sh
D=$1; S=$2; mkdir -p $D/phase2; echo "$S" > $D/phase2/symptom.txt
AGENTS=${AGENTS:-"opencode holmes kubeintellect k8sgpt kagent opsagent"}
run() { local name=$1; shift; local s=$(date +%s); timeout 900 "$@" > $D/phase2/$name.txt 2>&1; echo $(( $(date +%s)-s )) > $D/phase2/$name.seconds; }
for a in $AGENTS; do
    case $a in
        opencode) ( cd tools && run opencode opencode run "$S" ) & ;;
        holmes) run holmes holmes ask "$S" --config tools/holmes/cli-config.yaml --no-interactive --bash-always-deny --log-costs --json-output-file $D/phase2/holmes.json & ;;
        kubeintellect) run kubeintellect ./scripts/kubeintellect-ask.sh "$S" & ;;
        k8sgpt) run k8sgpt k8sgpt analyze --explain --namespace apps --backend openai --filter Pod,DaemonSet,Deployment,ReplicaSet,PersistentVolumeClaim,Service,Ingress,StatefulSet,Job,CronJob,Node,ValidatingWebhookConfiguration,MutatingWebhookConfiguration,ConfigMap,GatewayClass,Gateway,HTTPRoute,Log,Storage & ;;
        kagent) run kagent ./scripts/kagent-ask.sh "$S" & ;;
        opsagent) ./scripts/opsagent-run.sh $D "$S" & ;;
    esac
done
wait
