kubectl --namespace apps set resources deployment/orders --requests=cpu=50m --limits=cpu=500m
kubectl --namespace apps rollout status deployment/orders
