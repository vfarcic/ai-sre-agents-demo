kubectl --namespace apps patch httproute reports --type merge --patch '{"spec":{"rules":[{"backendRefs":[{"name":"reports","port":8080}]}]}}'
