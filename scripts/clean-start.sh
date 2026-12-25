#!/usr/bin/env bash
# Puts the apps back into a clean, healthy state before a scenario: fresh pods and database
# instances, no logs, restart counts or events left from earlier scenarios.
set -euo pipefail
kubectl --namespace apps rollout restart deployment orders reports
kubectl --namespace apps annotate clusters.postgresql.cnpg.io orders-db --overwrite \
    kubectl.kubernetes.io/restartedAt=$(date -u +%FT%TZ)
kubectl --namespace apps rollout status deployment orders --timeout=600s
kubectl --namespace apps rollout status deployment reports --timeout=600s
sleep 30
kubectl --namespace apps wait clusters.postgresql.cnpg.io orders-db --for=condition=Ready --timeout=900s
for i in $(seq 30); do
    [ "$(kubectl --namespace apps get pods --no-headers | grep -v -E 'Completed|1/1|2/2' | wc -l)" -eq 0 ] && break
    [ $i -eq 30 ] && { echo "apps pods not ready after 10 minutes"; kubectl --namespace apps get pods; exit 1; }
    sleep 20
done
kubectl --namespace apps delete events --all
# A HolmesGPT rollout check (tools/holmes/checks.yaml) ignores rollouts for 300 s after the one above.
# Wait it out, so it checks the scenario's own rollout.
if [ -n "$(kubectl get triggeredhealthchecks.holmesgpt.dev --all-namespaces --no-headers 2>/dev/null)" ]; then
    sleep 330
fi
