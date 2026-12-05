# Task 3: MySQL Read Replicas, RBAC, NetworkPolicy and Helm

DRAFT: results and screenshots are filled in only after running on my minikube cluster.

## What is here

| Path | What it does |
|---|---|
| `app/` | FastAPI app, image `webapp-api:task3`. Writes go to `mysql-write`, reads go to `mysql-read` (host names come from the ConfigMap). |
| `mysql/` | MySQL 8.4 image `webapp-mysql:task3`. `ROLE=write` is the primary (binlog + GTID). `ROLE=read` is a replica that connects to `mysql-write-0` and replicates. |
| `helm/webapp-stack/` | One Helm chart: ConfigMap, Secret, `mysql-write` (1 replica), `mysql-read` (2 replicas), API Deployment, Services, NetworkPolicy. |
| `rbac/dev-user-rbac.yaml` | Namespace `webapp-stack`, a Role and RoleBinding for user `dev-user`. |
| `scripts/create-dev-user.sh` | Creates the `dev-user` certificate user and kubeconfig context. |

## Design

- `mysql-write` StatefulSet (1 pod) is the only server that accepts writes. `mysql-read` StatefulSet (2 pods) copies every change with GTID replication and is set read-only.
- Two Services: `mysql-write` and `mysql-read`. The new ConfigMap `webapp-config` gives the app `WRITE_HOST=mysql-write` and `READ_HOST=mysql-read`. Passwords live in the Secret `webapp-secret`.
- `dev-user` is a client-certificate user. Its Role exists only in namespace `webapp-stack`, so it cannot touch other namespaces.
- NetworkPolicy `mysql-allow-app-only`: MySQL pods accept port 3306 only from pods labelled `app=webapp-api` and from other MySQL pods (needed for replication).
- Passwords in `values.yaml` are demo values for this task.

## Run it (Git Bash, minikube with a CNI that enforces NetworkPolicy, for example calico)

```bash
git clone https://github.com/MustafaEid926/Kubernetes-Course-Tasks.git
cd Kubernetes-Course-Tasks/Task-3

# 1. build images and load them into minikube
docker build -t webapp-api:task3 ./app
docker build -t webapp-mysql:task3 ./mysql
minikube image load webapp-api:task3
minikube image load webapp-mysql:task3

# 2. namespace + RBAC, then create the dev-user
kubectl apply -f rbac/dev-user-rbac.yaml
bash scripts/create-dev-user.sh

# 3. check dev-user has rights only in webapp-stack
kubectl auth can-i create deployments -n webapp-stack --as dev-user     # yes
kubectl auth can-i get pods -n default --as dev-user                    # no
kubectl auth can-i get nodes --as dev-user                              # no

# 4. install the chart AS dev-user
helm lint helm/webapp-stack
helm install webapp ./helm/webapp-stack --kube-context dev-user -n webapp-stack
kubectl --context dev-user -n webapp-stack get pods,svc,pvc,networkpolicy
kubectl --context dev-user -n webapp-stack rollout status statefulset/mysql-write
kubectl --context dev-user -n webapp-stack rollout status statefulset/mysql-read
helm list --kube-context dev-user -n webapp-stack

# 5. prove replication
kubectl --context dev-user -n webapp-stack exec mysql-read-0 -- bash -c 'mysql -uroot -p$MYSQL_ROOT_PASSWORD -e "SHOW REPLICA STATUS\G" | grep -E "Source_Host|Replica_IO_Running:|Replica_SQL_Running:"'
kubectl --context dev-user -n webapp-stack exec mysql-read-1 -- bash -c 'mysql -uroot -p$MYSQL_ROOT_PASSWORD -e "SHOW REPLICA STATUS\G" | grep -E "Source_Host|Replica_IO_Running:|Replica_SQL_Running:"'

# 6. app: write goes to mysql-write, read comes from a replica
kubectl --context dev-user -n webapp-stack port-forward svc/webapp-api 8080:80    # keep open, new terminal:
curl -X POST localhost:8080/notes -H "Content-Type: application/json" -d '{"text":"hello from write"}'
curl localhost:8080/notes
kubectl --context dev-user -n webapp-stack exec mysql-write-0 -- bash -c 'mysql -uroot -p$MYSQL_ROOT_PASSWORD -e "INSERT INTO appdb.notes(text) VALUES (\"x\")"'   # works
kubectl --context dev-user -n webapp-stack exec mysql-read-0 -- bash -c 'mysql -uroot -p$MYSQL_ROOT_PASSWORD -e "INSERT INTO appdb.notes(text) VALUES (\"x\")"'    # fails: read-only

# 7. NetworkPolicy test
kubectl --context dev-user -n webapp-stack run blocked --rm -it --restart=Never --image=mysql:8.4 -- mysql -h mysql-write -uappuser -papppass123 -e "select 1"   # times out
kubectl --context dev-user -n webapp-stack run allowed --rm -it --restart=Never --labels=app=webapp-api --image=mysql:8.4 -- mysql -h mysql-write -uappuser -papppass123 -e "select 1"   # works
```

## Results and screenshots

1. RBAC, `kubectl auth can-i` yes/no checks: `screenshots/01-rbac-can-i.png`
2. `helm install` output and `helm list`: `screenshots/02-helm-install.png`
3. All pods Running, services, PVCs, network policy: `screenshots/03-get-all.png`
4. Replication status on mysql-read-0 and mysql-read-1 (both Running Yes): `screenshots/04-replica-status.png`
5. App write and read via curl: `screenshots/05-app-write-read.png`
6. Insert on write works, insert on read fails (read-only): `screenshots/06-readonly.png`
7. NetworkPolicy: blocked pod times out, labelled pod connects: `screenshots/07-networkpolicy.png`

_Results text to be added after the run._
