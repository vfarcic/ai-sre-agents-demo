#!/usr/bin/env bash
# Installs HolmesGPT on the base cluster: the Helm chart with its operator, and the CLI config.
# Needs OPENAI_API_KEY. Run after ./setup.sh and `source .env`.
set -euo pipefail

kubectl create namespace holmes

kubectl --namespace holmes create secret generic holmes-llm-keys \
    --from-literal OPENAI_API_KEY=$OPENAI_API_KEY

helm upgrade --install holmes holmes \
    --repo https://robusta-charts.storage.googleapis.com \
    --version 0.50.0 --namespace holmes --values tools/holmes/values.yaml \
    --wait --timeout 10m
