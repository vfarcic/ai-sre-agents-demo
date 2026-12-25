case $PROVIDER in
    aws)
        aws rds start-db-instance --db-instance-identifier reports-db --region $DB_REGION
        aws rds wait db-instance-available --db-instance-identifier reports-db --region $DB_REGION ;;
    google)
        gcloud sql instances patch reports-db --project $PROJECT_ID --activation-policy ALWAYS --quiet ;;
    azure)
        az postgres flexible-server start --resource-group reports-db --name reports-db ;;
esac
