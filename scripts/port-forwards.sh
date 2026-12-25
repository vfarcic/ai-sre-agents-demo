#!/usr/bin/env bash
# (Re)starts the port-forwards the local agents need, when they aren't answering.
pf() { curl -s -o /dev/null --max-time 3 $2 || { pkill -f "port-forward svc/$1 " ; (nohup kubectl --namespace $3 port-forward svc/$1 $4 > /dev/null 2>&1 &); sleep 3; }; }
pf kube-prometheus-stack-prometheus http://localhost:9090/-/ready monitoring 9090:9090
pf kubeintellect http://localhost:8000/healthz kubeintellect 8000:8000
pf kagent-controller http://localhost:8083/ kagent 8083:8083
