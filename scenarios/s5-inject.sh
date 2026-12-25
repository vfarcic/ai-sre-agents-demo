# Needs a StorageClass that enforces volume sizes (EBS, Persistent Disk, Azure Disk).
# kind's local-path ignores them, so this would write about 8 GB to Docker's disk instead.
[ "$(kubectl get pvc --namespace apps orders-db-1 --output jsonpath='{.spec.storageClassName}')" = standard ] \
    && { echo "Scenario 5 doesn't work on kind; see the comment above."; exit 1; }
kubectl --namespace apps exec $(kubectl --namespace apps get cluster orders-db --output jsonpath="{.status.currentPrimary}") --container postgres -- psql --username postgres --dbname app --command "CREATE TABLE audit_log (id bigserial, payload text)"
for i in $(seq 1 40); do
  kubectl --namespace apps exec $(kubectl --namespace apps get cluster orders-db --output jsonpath="{.status.currentPrimary}") --container postgres -- psql --username postgres --dbname app --command "INSERT INTO audit_log (payload) SELECT md5(random()::text) || repeat(md5(random()::text), 30) FROM generate_series(1, 200000)" || break
done
