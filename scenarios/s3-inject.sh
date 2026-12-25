kubectl --namespace apps patch httproute reports --type merge --patch '{"spec":{"rules":[{"backendRefs":[{"name":"reports","port":8080,"weight":80},{"name":"reports-v2","port":8080,"weight":20}]}]}}'
