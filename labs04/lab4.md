# Lab 4 - Networking

> KIND edition: run from the repository root in PowerShell 7, after Lab 0. Run `kubectl config current-context` and ensure it is `kind-qakf`. Example IPs, pod names and output are illustrative. Use your own generated names. Keep manifests you create in the repository root. For internal HTTP requests use `Invoke-QakfHttp` (loaded in Lab 0); for host requests use `curl.exe`.

## 4.1 Explore CoreDNS
![Lab 4.1 final result](../diagrams/lab_4_coredns.png)
1. Create a `qakf/sbe` deployment in each of the `dev` and `prod` namespaces, using the `:v2` image in `dev` and the `:v1` image in `production`.

<details><summary>show commands</summary>
<p>

```powershell
$d = kubectl create deploy backend --image=qakf/sbe:v1 -n production --dry-run=client -o json | ConvertFrom-Json
$d.spec.template.spec.containers[0] | Add-Member -NotePropertyName imagePullPolicy -NotePropertyValue Never -Force
$d | ConvertTo-Json -Depth 100 | kubectl apply -n production -f -
$d = kubectl create deploy backend --image=qakf/sbe:v2 -n development --dry-run=client -o json | ConvertFrom-Json
$d.spec.template.spec.containers[0] | Add-Member -NotePropertyName imagePullPolicy -NotePropertyValue Never -Force
$d | ConvertTo-Json -Depth 100 | kubectl apply -n development -f -
```

</p>
</details>
<br/>

2. Expose them both as `clusterIP` services on `port` 80 with a `target-port` of 8080, giving them both a `name` of `backend`.

<details><summary>show commands</summary>
<p>

```powershell
kubectl expose deployment backend --port 80 --target-port 8080 --name backend --namespace production 
kubectl expose deployment backend --port 80 --target-port 8080 --name backend -n development
```

</p>
</details>
<br/>

3. We're going to use the `busybox` image to interact with DNS using nslookups. Create a pod named `nettools` in both the `dev` and `prod` namespaces. Use the `busybox` image. You'll need it to run a `command` of `sleep infinity` or it will immediately transition to a `completed` state.

<details><summary>show commands</summary>
<p>

```powershell
kubectl run nettools --image=busybox:1.37 -n production --command -- sleep infinity
kubectl run nettools --image=busybox:1.37 -n development --command -- sleep infinity
```

</p>
</details>
<br/>

4. Use `kubectl exec` to execute the command `nslookup backend` on the two pods in the two different namespaces.

<details><summary>show commands</summary>
<p>

```powershell
kubectl exec -it nettools -n production -- nslookup backend
kubectl exec -it nettools -n development -- nslookup backend
```

</p>
</details>
<br/>


Example output:

```
Server:         10.96.0.10
Address:        10.96.0.10:53

** server can't find backend.cluster.local: NXDOMAIN

Name:   backend.development.svc.cluster.local
Address: 10.107.29.209

** server can't find backend.svc.cluster.local: NXDOMAIN

** server can't find backend.cluster.local: NXDOMAIN


** server can't find backend.svc.cluster.local: NXDOMAIN

command terminated with exit code 1
```
<br/>

Note that CoreDNS tried a lot of variations of the name `backend` but one of the first was for `backend.development.svc.clsuter.local` in this case. When run against the prod namespace, it'll look there. This is to illustrate that CoreDNS "knows" which namespace a pod is running in and returns the appropriate lookup.

5. There's only one placeholder remaining in our simple front end application, for the data from the backing service. Let's finish that off now by `apply`ing (a copy of) the sfe deployment in both namespaces. Use the name and labels `frontend` (required for Lab 6).

<details><summary>show command</summary>
<p>

```powershell
kubectl apply -n production -f lab4frontend.yaml
kubectl apply -n development -f lab4frontend.yaml
```

</p>
</details>
<br/>

6. Get the new pods' details either from the dev or the prod namespaces. It doesn't matter which. Ask for `wide` output so you can see their IP addresses.

<details><summary>show command</summary>
<p>

```powershell
kubectl -n production get pods --output wide
```

</p>
</details>
<br/>

Example output (modified):

```
NAME                          READY   STATUS    RESTARTS   AGE   IP               NODE
frontend-5b6dcf74cb-kvvvn     1/1     Running   0          14m   192.168.29.154   k8s-worker-0   lab4backend-676f7c57f-26cjm   1/1     Running   0          78m   192.168.230.25   k8s-worker-1   nettools                      1/1     Running   0          7m    192.168.230.30   k8s-worker-1
```

<br/>

7. Get a frontend pod IP from the preceding output and use `Invoke-QakfHttp "http://POD-IP:8080"` (replace POD-IP). You should see a v2 message in the dev namespace and a v1 message in production.

8. **Optional but maybe interesting** `exec` into one of your frontend pods and run `cat /code/app/main.py`. See (around the 25th line) it's just asking for "http://backend"? That's basically what you did earlier with the nslookups. CoreDNS still knows which namespace your workload is running in. And the lack of a port number is why we had to have the service listening on port 80 but forwarding to 8080 (which the app is listening on).

## 4.2 Install an ingress controller

![Lab 4.2 final result](../diagrams/lab_4_ingress.png)

Because we've exposed the back- and front-end services as `clusterIP`s, we can't currently reach them from "outside" the cluster (the host machine). That's fine for the backend services, but the frontend needs to be reachable. If we were running in a cloud, we could expose the two frontends with two load balancer services, or use the cloud vendor's ingress controller. We'll use a couple of ingress rules behind a single Traefik ingress controller.

9. Run the following command to install an Traefik Ingress Controller. A whole bunch of resources will be created. Helm is a package manager for Kubernetes, which we haven't covered yet, but we will, in the very next module.

```powershell
helm install traefik traefik  --repo https://kubernetes.github.io/traefik  --namespace traefik --create-namespace
```

10. Check that the ingress service is running. Get a list of all services in all namespaces.

<details><summary>show command</summary>
<p>

```powershell
kubectl get services --all-namespaces
```

</p>
</details>
<br/>

Example output (modified):

```
NAMESPACE       NAME                                 TYPE           CLUSTER-IP       EXTERNAL-IP   PORT(S)                      AGE
development     backend                              ClusterIP      10.102.60.108    <none>        80/TCP                       14m
production      backend                              ClusterIP      10.105.142.21    <none>        80/TCP                       19m
traefik   traefik             NodePort       10.107.57.60     <none>        80:30081/TCP   72s
traefik   traefik-dashboard (if present)                      72s
```

<br/>

11. Browse to http://localhost:8088. Expect HTTP 404 until routes exist. The controller Service uses NodePort 30081, mapped to host port 8088.

## 4.3 Expose the frontends

12. Expose both of the frontends in the two different namespaces. Expose them both as `clusterIP` services on `port` 80 with a `target-port` of 8080, giving them both a `name` of `frontend`.

<details><summary>show commands</summary>
<p>

```powershell
kubectl expose deployment frontend --port 80 --target-port 8080 --name frontend --namespace production 
kubectl expose deployment frontend --port 80 --target-port 8080 --name frontend -n development
```

</p>
</details>
<br/>

13. Check that you can reach them both by finding their IP addresses and **cURL**ing them.

<details><summary>show command</summary>
<p>

```powershell
kubectl get svc -A
Invoke-QakfHttp http://frontend.development.svc.cluster.local
Invoke-QakfHttp http://frontend.production.svc.cluster.local
```

</p>
</details>
<br/>

14. Create an ingress rule for the dev frontend using dev.localhost in the dev namespace. You might want to call the file `devingress.yaml`.

<details><summary>show command</summary>
<p>

devingress.yaml:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: dev-ingress
  namespace: development
spec:
  ingressClassName: traefik
  rules:
  - host: dev.localhost
    http:
      paths:
      - path: /
        pathType: ImplementationSpecific
        backend:
          service:
            name: frontend
            port:
              number: 80
```

</p>
</details>
<br/>

15. Create the ingress.

<details><summary>show command</summary>
<p>

```powershell
kubectl create -f devingress.yaml
```

</p>
</details>
<br/>

16. Run `curl.exe -H "Host: dev.localhost" http://127.0.0.1:8088` or browse to http://dev.localhost:8088 if your browser resolves .localhost. 

17. Create another ingress for the production namespace. It will be very similar to the devingress.yaml, but you need to make sure you change all the bits that need to change.

<details><summary>show command</summary>
<p>

prodingress.yaml:

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: prod-ingress    #change this from dev
  namespace: production #change this from dev
spec:
  ingressClassName: traefik
  rules:
  - host: prod.localhost
    http:
      paths:
      - path: /
        pathType: ImplementationSpecific
        backend:
          service:
            name: frontend
            port:
              number: 80
```

</p>
</details>
<br/>

18. Apply and test the prodingress.yaml file, similar to steps 15 and 16 above (use Host: prod.localhost in those commands).

<details><summary>Stretch goal - optional exercise</summary>
<p>

19. **Optional stretch goal** create the backend deployment and service, the frontend deployment and service and an ingress in the `test` namespace as well. You might want to change the backend deployment's image versions to dev:v3, test:v2 and prod:v1 (because there's a reason we created three of them!)

</p>
</details>
<br/>

20. That's it, you're done! Let your instructor know that you've finished the lab.