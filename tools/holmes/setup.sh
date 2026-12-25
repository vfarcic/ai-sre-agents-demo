#!/usr/bin/env bash
# Installs HolmesGPT on the base cluster: the Helm chart with its operator, its API on
# localhost:30080 for agents, and the API key in .env. Run after ./setup.sh and `source .env`.
#
# HOLMES_MODEL picks the model, in LiteLLM's provider/model form (default openai/gpt-6.2-sol),
# and needs that provider's key exported: OPENAI_API_KEY, ANTHROPIC_API_KEY, GEMINI_API_KEY...
# Every *_API_KEY variable from the list below that is set goes into the holmes-llm-keys Secret.
# Extra arguments go to helm (e.g. --values tools/holmes/values-crds.yaml). API clients can ask
# for approval before changes (ENABLE_CHAT_API_TOOL_APPROVAL); agents/holmes/holmes-chat.sh does.
set -euo pipefail

HOLMES_MODEL=${HOLMES_MODEL:-openai/gpt-6.2-sol}

kubectl create namespace holmes --dry-run=client --output yaml | kubectl apply --filename -

KEYS=""
for KEY in OPENAI_API_KEY ANTHROPIC_API_KEY GEMINI_API_KEY AZURE_API_KEY OPENROUTER_API_KEY; do
    [ -n "${!KEY:-}" ] && KEYS="$KEYS --from-literal $KEY=${!KEY}"
done
[ -n "$KEYS" ] || { echo "Export the API key for $HOLMES_MODEL first."; exit 1; }

kubectl --namespace holmes create secret generic holmes-llm-keys $KEYS \
    --dry-run=client --output yaml | kubectl apply --filename -

helm upgrade --install holmes holmes \
    --repo https://robusta-charts.storage.googleapis.com \
    --version 0.50.0 --namespace holmes --values tools/holmes/values.yaml \
    --set additionalEnvVars[0].name=MODEL \
    --set additionalEnvVars[0].value=$HOLMES_MODEL \
    --set additionalEnvVars[1].name=ENABLE_CHAT_API_TOOL_APPROVAL \
    --set-string additionalEnvVars[1].value=true \
    --wait --timeout 10m "$@"

kubectl apply --filename tools/holmes/api-nodeport.yaml

# The API answers on localhost:30080 a few seconds after the pod is ready.
for i in $(seq 30); do
    curl -s -o /dev/null --max-time 3 http://localhost:30080/healthz && break
    [ $i -eq 30 ] && { echo "HolmesGPT API not answering on localhost:30080"; exit 1; }
    sleep 5
done

HOLMES_API_KEY=$(kubectl --namespace holmes get secret holmes-holmes-api-auth \
    --output jsonpath='{.data.apiKey}' | base64 -d)

grep -v '^export HOLMES_' .env > .env.tmp && mv .env.tmp .env

cat >> .env <<EOT
export HOLMES_MODEL=$HOLMES_MODEL
export HOLMES_URL=http://localhost:30080
export HOLMES_API_KEY=$HOLMES_API_KEY
EOT

echo "Done. Run: source .env"
