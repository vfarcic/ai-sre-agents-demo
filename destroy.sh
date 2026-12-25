#!/usr/bin/env bash
# Removes everything setup.sh and the agents' setup scripts created, in the cloud included.
# Run inside `devbox shell`.
set -euo pipefail

source .env

echo "### The cloud database (Crossplane deletes it and its network)"

kubectl --namespace apps delete sqls.devopstoolkit.live reports-db --ignore-not-found

if [ "$PROVIDER" = azure ]; then
    kubectl --namespace apps wait flexibleservers.dbforpostgresql.azure.com --all \
        --for=delete --timeout=1800s
    kubectl --namespace apps wait resourcegroups.resources.azure.com --all \
        --for=delete --timeout=1800s
else
    # Wait for the cloud resources (namespaced, hence --namespace). The SQL provider's objects
    # (the database and user inside PostgreSQL) are left out: their credentials Secret goes
    # away with the instance, so they can never finish deleting. They go below.
    for i in $(seq 180); do
        [ -z "$(kubectl --namespace apps get managed --output name | grep -v postgresql.sql)" ] && break
        [ $i -eq 180 ] && { echo "cloud resources still there after 30 minutes"; kubectl --namespace apps get managed; exit 1; }
        sleep 10
    done
fi

# The PostgreSQL server is gone, and so is whatever was inside it.
for RESOURCE in $(kubectl --namespace apps get managed --output name | grep postgresql.sql); do
    kubectl --namespace apps patch $RESOURCE --type merge --patch '{"metadata":{"finalizers":null}}'
done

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
