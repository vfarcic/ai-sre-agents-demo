# Grow the volume the way CloudNativePG documents it: in the Cluster resource.
kubectl --namespace apps patch cluster orders-db --type merge --patch '{"spec":{"storage":{"size":"3Gi"}}}'
# Wait up to 10 minutes for CloudNativePG to resize the PVCs on its own.
for i in $(seq 1 40); do
  SIZES=$(kubectl --namespace apps get pvc orders-db-1 orders-db-2 --output jsonpath='{.items[*].status.capacity.storage}')
  echo "$(date -u +%T) PVC capacity: $SIZES"
  [ "$SIZES" = "3Gi 3Gi" ] && break
  sleep 15
done
# If it didn't, resize the PVCs directly.
if [ "$SIZES" != "3Gi 3Gi" ]; then
  echo "CloudNativePG did not resize the PVCs; patching them directly"
  kubectl --namespace apps patch pvc orders-db-1 --patch '{"spec":{"resources":{"requests":{"storage":"3Gi"}}}}'
  kubectl --namespace apps patch pvc orders-db-2 --patch '{"spec":{"resources":{"requests":{"storage":"3Gi"}}}}'
fi
kubectl --namespace apps wait cluster orders-db --for=condition=Ready --timeout=600s
PRIMARY=$(kubectl --namespace apps get cluster orders-db --output jsonpath='{.status.currentPrimary}')
kubectl --namespace apps exec $PRIMARY --container postgres -- psql --username postgres --dbname app --command "DROP TABLE IF EXISTS audit_log"
