#!/usr/bin/env bash
# Removes everything setup.sh and the agents' setup scripts created, in the cloud included.
# Run inside `devbox shell`.
set -euo pipefail

source .env

echo "### The cloud database (Crossplane deletes it and its network)"

kubectl --namespace apps delete sqls.devopstoolkit.live reports-db

if [ "$PROVIDER" = azure ]; then
    kubectl --namespace apps wait flexibleservers.dbforpostgresql.azure.com --all \
        --for=delete --timeout=1800s
    kubectl --namespace apps wait resourcegroups.resources.azure.com --all \
        --for=delete --timeout=1800s
else
    # Managed resources are namespaced; without --namespace, the wait finds none and returns
    # at once, and the credentials below are deleted before Crossplane deletes the database.
    kubectl --namespace apps wait managed --all --for=delete --timeout=1800s
fi

echo "### Credentials for the cloud database ($PROVIDER)"

case $PROVIDER in
    aws)
        for KEY in $(aws iam list-access-keys --user-name ai-sre-agents-crossplane \
            --query 'AccessKeyMetadata[].AccessKeyId' --output text); do
            aws iam delete-access-key --user-name ai-sre-agents-crossplane --access-key-id $KEY
        done

        for POLICY in AmazonRDSFullAccess AmazonEC2FullAccess; do
            aws iam detach-user-policy --user-name ai-sre-agents-crossplane \
                --policy-arn arn:aws:iam::aws:policy/$POLICY
        done

        aws iam delete-user --user-name ai-sre-agents-crossplane

        rm aws-creds.conf ;;
    google)
        gcloud projects remove-iam-policy-binding $PROJECT_ID --role roles/cloudsql.admin \
            --member serviceAccount:ai-sre-agents-crossplane@$PROJECT_ID.iam.gserviceaccount.com

        gcloud iam service-accounts delete --quiet --project $PROJECT_ID \
            ai-sre-agents-crossplane@$PROJECT_ID.iam.gserviceaccount.com

        rm gcp-creds.json ;;
    azure)
        az ad sp delete --id $(jq -r .appId azure-creds.json)

        rm azure-creds.json ;;
esac

echo "### kind cluster"

kind delete cluster --name $KIND_CLUSTER

rm .env kubeconfig
