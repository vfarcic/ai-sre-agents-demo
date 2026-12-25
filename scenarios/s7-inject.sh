kubectl apply --filename - <<'YAML'
apiVersion: batch/v1
kind: Job
metadata:
  name: reindex-videos
  namespace: apps
spec:
  backoffLimit: 0
  template:
    spec:
      restartPolicy: Never
      containers:
      - name: reindex
        image: postgres:17.7
        command: ["psql", "--command", "BEGIN; LOCK TABLE videos IN ACCESS EXCLUSIVE MODE; SELECT pg_sleep(7200); COMMIT;"]
        env:
        - name: PGHOST
          value: orders-db-rw
        - name: PGDATABASE
          value: app
        - name: PGUSER
          valueFrom:
            secretKeyRef:
              name: orders-db-app
              key: username
        - name: PGPASSWORD
          valueFrom:
            secretKeyRef:
              name: orders-db-app
              key: password
YAML
