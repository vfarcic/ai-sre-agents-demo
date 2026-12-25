# Stops the cloud database behind `reports`, the way someone would from the cloud console.
case $PROVIDER in
    aws)
        aws rds stop-db-instance --db-instance-identifier reports-db --region $DB_REGION
        for i in $(seq 60); do
            [ "$(aws rds describe-db-instances --db-instance-identifier reports-db --region $DB_REGION \
                --query 'DBInstances[0].DBInstanceStatus' --output text)" = stopped ] && break
            sleep 30
        done ;;
    google)
        gcloud sql instances patch reports-db --project $PROJECT_ID --activation-policy NEVER --quiet ;;
    azure)
        az postgres flexible-server stop --resource-group reports-db --name reports-db ;;
esac
