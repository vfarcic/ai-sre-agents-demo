kubectl --namespace apps delete cronjob db-connection-check
kubectl --namespace apps patch cluster orders-db --type json --patch '[{"op":"remove","path":"/spec/postgresql/parameters/max_connections"}]'
