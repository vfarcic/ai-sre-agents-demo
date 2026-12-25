kubectl --namespace apps delete job reindex-videos --cascade=foreground

kubectl --namespace apps rollout restart deployment orders

kubectl --namespace apps rollout status deployment orders
