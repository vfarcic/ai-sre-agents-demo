#!/usr/bin/env bash
# Builds the base every AI SRE agent demo starts from: a local kind cluster with Prometheus,
# CloudNativePG, Envoy Gateway and Crossplane, and two apps. `orders` uses a CloudNativePG
# database inside the cluster. `reports` uses a managed PostgreSQL database that Crossplane
# creates outside it, in AWS, Google Cloud or Azure (PROVIDER).
# Each agent is installed afterwards by its own script in tools/<agent>/setup.sh.
#
# Run inside `devbox shell`, with Docker running. Before running it:
#   PROVIDER=aws     export AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY
#   PROVIDER=google  run `gcloud auth login` and export PROJECT_ID (a project with billing)
#   PROVIDER=azure   run `az login`
# Takes about 20 minutes, most of it waiting for the cloud database. The cloud database costs
# money until ./destroy.sh is run. Writes .env with the variables later commands need.
set -euo pipefail

case "${PROVIDER:-}" in
    aws)
        [ -n "${AWS_ACCESS_KEY_ID:-}" ] && [ -n "${AWS_SECRET_ACCESS_KEY:-}" ] \
            || { echo "Export AWS_ACCESS_KEY_ID and AWS_SECRET_ACCESS_KEY first."; exit 1; } ;;
    google)
        [ -n "${PROJECT_ID:-}" ] || { echo "Export PROJECT_ID first."; exit 1; }
        gcloud auth print-access-token > /dev/null \
            || { echo "Run gcloud auth login first."; exit 1; } ;;
    azure)
        az account show > /dev/null || { echo "Run az login first."; exit 1; } ;;
    *)
        echo "Export PROVIDER (aws, google or azure) first."; exit 1 ;;
esac

export KIND_CLUSTER=${KIND_CLUSTER:-ai-sre-agents}

export KUBECONFIG=$PWD/kubeconfig

echo "### kind cluster"

kind create cluster --name $KIND_CLUSTER --config kind.yaml --kubeconfig $KUBECONFIG

echo "### Prometheus, CloudNativePG, Envoy Gateway, Crossplane"

helm upgrade --install kube-prometheus-stack kube-prometheus-stack \
    --repo https://prometheus-community.github.io/helm-charts \
    --version 96.9.3 --namespace monitoring --create-namespace \
    --set prometheus.prometheusSpec.podMonitorSelectorNilUsesHelmValues=false \
    --set prometheus.prometheusSpec.serviceMonitorSelectorNilUsesHelmValues=false \
    --set prometheus.prometheusSpec.ruleSelectorNilUsesHelmValues=false \
    --set grafana.enabled=false \
    --wait --timeout 10m

helm upgrade --install cnpg cloudnative-pg \
    --repo https://cloudnative-pg.github.io/charts \
    --version 0.30.0 --namespace cnpg-system --create-namespace --wait

helm upgrade --install eg oci://docker.io/envoyproxy/gateway-helm \
    --version v1.10.1 --namespace envoy-gateway-system --create-namespace --wait

helm upgrade --install crossplane crossplane \
    --repo https://charts.crossplane.io/stable \
    --version 2.5.0 --namespace crossplane-system --create-namespace \
    --values crossplane/values.yaml --wait

kubectl create namespace apps

echo "### Credentials for the cloud database ($PROVIDER)"

case $PROVIDER in
    aws)
        export DB_COMPOSITION=aws DB_REGION=us-east-1 DB_VERSION=17.12

        aws iam create-user --user-name ai-sre-agents-crossplane

        aws iam attach-user-policy --user-name ai-sre-agents-crossplane \
            --policy-arn arn:aws:iam::aws:policy/AmazonRDSFullAccess

        aws iam attach-user-policy --user-name ai-sre-agents-crossplane \
            --policy-arn arn:aws:iam::aws:policy/AmazonEC2FullAccess

        aws iam create-access-key --user-name ai-sre-agents-crossplane \
            --query 'AccessKey.[AccessKeyId,SecretAccessKey]' --output text \
            | awk '{print "[default]\naws_access_key_id = "$1"\naws_secret_access_key = "$2}' \
            > aws-creds.conf

        kubectl --namespace crossplane-system create secret generic aws-creds \
            --from-file creds=aws-creds.conf ;;
    google)
        export DB_COMPOSITION=google DB_REGION=us-east1 DB_VERSION=17

        gcloud services enable sqladmin.googleapis.com --project $PROJECT_ID

        gcloud iam service-accounts create ai-sre-agents-crossplane --project $PROJECT_ID

        gcloud projects add-iam-policy-binding $PROJECT_ID --role roles/cloudsql.admin \
            --member serviceAccount:ai-sre-agents-crossplane@$PROJECT_ID.iam.gserviceaccount.com

        gcloud iam service-accounts keys create gcp-creds.json --project $PROJECT_ID \
            --iam-account ai-sre-agents-crossplane@$PROJECT_ID.iam.gserviceaccount.com

        kubectl --namespace crossplane-system create secret generic gcp-creds \
            --from-file creds=gcp-creds.json ;;
    azure)
        # crossplane-sql's `azure` composition uses Single Server, which Azure retired;
        # `azure-aso` creates a Flexible Server through Azure Service Operator.
        export DB_COMPOSITION=azure-aso DB_REGION=eastus DB_VERSION=17

        helm upgrade --install cert-manager cert-manager \
            --repo https://charts.jetstack.io --version v1.22.0 \
            --namespace cert-manager --create-namespace --set crds.enabled=true --wait

        helm upgrade --install aso2 azure-service-operator \
            --repo https://raw.githubusercontent.com/Azure/azure-service-operator/main/v2/charts \
            --version 2.23.0 --namespace azureserviceoperator-system --create-namespace \
            --set crdPattern='resources.azure.com/*;dbforpostgresql.azure.com/*' --wait

        export AZURE_SUBSCRIPTION_ID=$(az account show --query id --output tsv)

        az ad sp create-for-rbac --name ai-sre-agents-crossplane --role Contributor \
            --scopes /subscriptions/$AZURE_SUBSCRIPTION_ID > azure-creds.json

        kubectl --namespace apps create secret generic aso-credential \
            --from-literal AZURE_SUBSCRIPTION_ID=$AZURE_SUBSCRIPTION_ID \
            --from-literal AZURE_TENANT_ID=$(jq -r .tenant azure-creds.json) \
            --from-literal AZURE_CLIENT_ID=$(jq -r .appId azure-creds.json) \
            --from-literal AZURE_CLIENT_SECRET=$(jq -r .password azure-creds.json) ;;
esac

echo "### Crossplane providers and the SQL composition"

for f in crossplane/common-*.yaml; do kubectl apply --filename $f; done

[ -f crossplane/provider-$PROVIDER.yaml ] && kubectl apply --filename crossplane/provider-$PROVIDER.yaml

kubectl apply --filename crossplane/definition.yaml

kubectl apply --filename crossplane/compositions.yaml

kubectl wait providers.pkg.crossplane.io --all --for=condition=healthy --timeout=900s

[ -f crossplane/config-$PROVIDER.yaml ] && kubectl apply --filename crossplane/config-$PROVIDER.yaml

[ -f crossplane/config-$PROVIDER.yaml.tmpl ] && envsubst < crossplane/config-$PROVIDER.yaml.tmpl | kubectl apply --filename -

echo "### Apps, databases (the cloud database takes about 15 minutes), traffic, ops-tools"

kubectl --namespace apps create secret generic reports-db-password \
    --from-literal password=$(openssl rand -hex 16)

envsubst < kubernetes/reports-db.yaml.tmpl | kubectl apply --filename -

kubectl apply --filename kubernetes/orders-db.yaml

kubectl apply --filename kubernetes/apps.yaml

kubectl --namespace apps wait clusters.postgresql.cnpg.io/orders-db --for=condition=Ready --timeout=600s

kubectl --namespace apps wait sqls.devopstoolkit.live/reports-db --for=condition=Ready --timeout=1800s

kubectl apply --filename kubernetes/reports-db-schema.yaml

kubectl --namespace apps wait job/reports-db-schema --for=condition=complete --timeout=300s

kubectl --namespace apps rollout restart deployment/reports

kubectl apply --filename kubernetes/traffic.yaml

kubectl apply --filename kubernetes/ops-tools.yaml

cat > .env <<EOT
export PROVIDER=$PROVIDER
export KIND_CLUSTER=$KIND_CLUSTER
export KUBECONFIG=$KUBECONFIG
export DB_COMPOSITION=$DB_COMPOSITION
export DB_REGION=$DB_REGION
export PROJECT_ID=${PROJECT_ID:-}
export AZURE_SUBSCRIPTION_ID=${AZURE_SUBSCRIPTION_ID:-}
EOT

echo "Done. Run: source .env, then install an agent with tools/<agent>/setup.sh"
