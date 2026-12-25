kubectl --namespace apps set env deployment/orders DB_ENDPOINT=orders-db-rw
kubectl --namespace apps rollout status deployment/orders
