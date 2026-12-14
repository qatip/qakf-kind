# Lab 3 – Volumes and Data

## Our journey – configuring the application

In Lab 1 you ran the backend and explored how Kubernetes maintains and updates application instances. In Lab 2 you ran the same frontend in development and production and used the Downward API to tell each instance which namespace it belonged to.

Imagine that both environments now need different settings, such as a colour scheme, and different credentials. We could build a separate container image for each environment, but that would make releases harder to manage. Instead, we want to reuse the same image and supply its configuration when it runs.

We also need to understand where an application can write data and what happens to that data when a Pod is replaced.

```text
                 Same frontend image: qakf/sfe:v1
                      /                     \
                     v                       v
              Development                Production
              ConfigMap: purple           ConfigMap: green
              Secret: dev password       Secret: prod password
```

By the end of this lab, you will have configured the frontend differently in each namespace without rebuilding its image. In Lab 4 we will connect the frontend to the backend and provide a more permanent way for users to access the application.

## What you will learn

- Mount an `emptyDir` volume and observe its lifetime.
- Supply a web page through a ConfigMap mounted as files.
- Supply environment-specific configuration through a ConfigMap and environment variables.
- Mount a Secret as files and inspect how the application uses it.
- Reuse an application manifest across namespaces.

## Preparing your workspace

Keep this lab open in Preview, your file editor alongside it and your original PowerShell terminal visible. Use **Open to the Side** when opening YAML files for the first time, as in Labs 1 and 2. Use the Explorer (files) icon to hide or restore Explorer when needed. Allow Auto Save to finish before applying an edited manifest.

All files created in this lab belong directly in the course root (`C:\qakf-kind`), not inside `labs03` or your Windows home directory. Keep the files when you finish the lab.

Run:

```powershell
Set-Location C:\qakf-kind
kubectl config current-context
```

The context must be `kind-qakf`. If it is not, stop and ask your instructor.

```powershell
kubectl get namespaces
kubectl get pods,rs,deploy,svc -n default
```

The `development` and `production` namespaces should exist and be Active. The default namespace should contain no application workloads and only the built-in `kubernetes` Service. You should also have `lab2frontend.yaml` in the course root from Lab 2. If any of these prerequisites are missing, ask your instructor before proceeding.

We will use the internal HTTP helper introduced in Lab 1. Check that it is available:

```powershell
Get-Command Invoke-QakfHttp
```

If it is not available, load it into your current terminal:

```powershell
. .\environment\Use-QAKF.ps1
```

Remember that the helper sends HTTP requests from inside the cluster. For browser access from Windows, we will use temporary port forwarding, just as in Lab 2.

## 3.1 – Volume mounts

### Task 1 – Explore emptyDir volumes

When a container runs an application, that application may need somewhere to store or retrieve data. This could include configuration files, uploaded documents or information generated while the application is running.

Although a container has its own writable filesystem, changes made to that filesystem are lost when the container is replaced. We may also need to make the same files available to more than one container within a Pod.

Kubernetes allows us to provide storage independently of the container's writable filesystem by defining a **volume** within the Pod specification. We can then make that volume accessible to an application by **mounting** it at a directory inside the container. Think of mounting as making the contents of a storage location appear at a particular filesystem path.

There are two parts to this configuration:

- **Volume (`volumes`)** – defines the storage available to the Pod, including its name and type.
- **Volume mount (`volumeMounts`)** – identifies a volume by name and specifies the directory at which it appears inside a particular container.

The application does not need to understand Kubernetes or how the underlying storage is provided. It simply reads and writes files at the specified directory.

In this exercise, we will use a small key/value store. A key/value store associates a name (the key) with a piece of information (the value). Our application stores each key as a file in a directory called `/data`. Initially that directory does not exist, so the application will be unable to save information.

We will resolve this by defining a volume named `data-volume`, of type `emptyDir`, and mounting it at `/data` inside the container.

<p align="left">
  <img src="../diagrams/lab3-emptydir-volume.png"
       alt="Kubernetes Pod and emptyDir volume"
       width="500">
</p>

An `emptyDir` volume starts empty and exists for the lifetime of the Pod. Its contents survive individual container restarts within that Pod, but are lost when the Pod is deleted. We will demonstrate the effect of deleting and recreating the Pod later in this exercise.

#### Run the application without a volume

The `abhirockzz/kvstore` application listens on port 8080 and stores each key as a file under `/data`. First generate a Pod manifest without creating the Pod:

```powershell
kubectl run kvstore --image=abhirockzz/kvstore:latest --image-pull-policy=Never --dry-run=client -o yaml > lab3kv.yaml
```

The image is already available on the training nodes. `Never` tells Kubernetes to use that local image rather than pull it from a registry.

Open `lab3kv.yaml` to the side. Notice that there is no volume or volume mount in the generated specification yet.

```powershell
kubectl apply -f lab3kv.yaml
kubectl wait --for=condition=Ready pod/kvstore --timeout=120s
kubectl get pod kvstore -o wide
```

Example output (some columns omitted):

```text
NAME      READY   STATUS    IP           NODE
kvstore   1/1     Running   10.244.1.8   qakf-worker
```

Obtain the Pod IP and try to store a value:

```powershell
$ip = kubectl get pod kvstore -o jsonpath='{.status.podIP}'
Invoke-QakfHttp "http://${ip}:8080/save" -Data "name=Nefertiti"
```

The application should report an error similar to:

```text
Failed to create file /data/name due to --- open /data/name: no such file or directory
```

**What happened?** The Pod is running and the application is responding, but it cannot save data because its expected directory does not exist. This is an intentional failure, not a problem with the cluster.

#### Add a volume

We have established that the application needs a writable directory at `/data`. Rather than modify the container image, we will ask Kubernetes to create an `emptyDir` volume and mount it at that path, as illustrated above.

The volume is defined once at Pod level. The container refers to it by name and specifies where it should appear in its filesystem. Kubernetes makes that directory available before the container starts.

Delete the existing Pod before changing its specification:

```powershell
kubectl delete pod kvstore
```

Edit `lab3kv.yaml` to match the following (generated metadata and status fields may remain):

```yaml
apiVersion: v1
kind: Pod
metadata:
  labels:
    run: kvstore
  name: kvstore
spec:
  containers:
  - image: abhirockzz/kvstore:latest
    imagePullPolicy: Never
    name: kvstore
    volumeMounts:
    - mountPath: /data
      name: data-volume
  volumes:
  - name: data-volume
    emptyDir: {}
```

Notice that `volumes` belongs to the Pod's `spec`, while `volumeMounts` belongs to the container. The matching name `data-volume` connects the two. Kubernetes makes the volume available at `/data` inside the container.

Allow Auto Save to finish and recreate the Pod:

```powershell
kubectl apply -f lab3kv.yaml
kubectl wait --for=condition=Ready pod/kvstore --timeout=120s
```

Obtain the IP again. The replacement Pod may have a different IP address.

```powershell
$ip = kubectl get pod kvstore -o jsonpath='{.status.podIP}'
Invoke-QakfHttp "http://${ip}:8080/save" -Data "name=Nefertiti"
```

Expected response:

```text
Saved value Nefertiti to /data/name
```

Now read the value back:

```powershell
Invoke-QakfHttp "http://${ip}:8080/read/name"
```

Expected response:

```text
Nefertiti
```

If you wish, save another key using the same pattern and read it back. Each key corresponds to a file in the mounted directory.

**Checkpoint:** You should be able to save and read a value successfully. If not, check the volume name, mount path and YAML indentation before asking your instructor.

#### Observe the lifetime of the volume

Before running the following commands, predict whether your saved value will still exist after the Pod is deleted and recreated from the same manifest.

```powershell
kubectl delete pod kvstore
kubectl apply -f lab3kv.yaml
kubectl wait --for=condition=Ready pod/kvstore --timeout=120s
$ip = kubectl get pod kvstore -o jsonpath='{.status.podIP}'
Invoke-QakfHttp "http://${ip}:8080/read/name"
```

The previously stored value should no longer be available. The exact error response may vary. The new Pod has a new, empty volume even though its name and manifest are the same.

**What did we learn?** A volume is not necessarily persistent storage. `emptyDir` is useful for temporary files or sharing data within a Pod, but not for information that must survive Pod replacement. Kubernetes supports other volume types for longer-lived storage.

Optional stretch: inspect the mounted directory from inside the Pod, without needing to access the KIND node or Docker Desktop. Save a value again, then run:

```powershell
Invoke-QakfHttp "http://${ip}:8080/save" -Data "name=Nefertiti"
kubectl exec kvstore -- ls /data
```

If the image contains the `ls` utility, you should see a file named `name`. The HTTP exercise above is the required verification; this optional command depends on the utilities included in the image.

Clean up:

```powershell
kubectl delete pod kvstore
```

Keep `lab3kv.yaml`, but close its editor tab.

## 3.2 – ConfigMaps

### Task 2 – Supply a web page using a ConfigMap

A ConfigMap stores non-sensitive configuration as key/value pairs. Kubernetes can provide those values to containers as environment variables or as files mounted in a volume.

We will use an Apache web server to demonstrate the file approach. Rather than rebuilding the web server image to include our own home page, we will supply the page through Kubernetes.

#### Deploy the original web server

Generate a Deployment manifest for three replicas:

```powershell
kubectl create deployment lab3web --image=httpd:2.4 --replicas=3 --dry-run=client -o yaml > lab3web.yaml
```

Open `lab3web.yaml` to the side. Add `imagePullPolicy: Never` at the same indentation as the container image. Keep the generated fields and container name.

```yaml
      containers:
      - image: httpd:2.4
        imagePullPolicy: Never
        name: httpd
```

This is an excerpt, not the entire manifest.

```powershell
kubectl apply -f lab3web.yaml
kubectl rollout status deployment/lab3web --timeout=120s
kubectl expose deployment lab3web --port=80
kubectl get service lab3web
```

The Service defaults to type `ClusterIP`, giving the three Pods a stable internal access point. We do not need a NodePort because we will test it from inside the cluster.

```powershell
$ip = kubectl get svc lab3web -o jsonpath='{.spec.clusterIP}'
Invoke-QakfHttp "http://$ip"
```

Expected response (HTML source):

```html
<html><body><h1>It works!</h1></body></html>
```

This is the page supplied by the original Apache image.

#### Create our own configuration

In Explorer, create a new file named `index.html` directly under `QAKF-KIND`. Open it to the side and paste the following content:

```html
<html><body><h1>Welcome to my home page!</h1></body></html>
```

Feel free to personalise the message. Allow Auto Save to finish.

Create a ConfigMap named `homepage` from the file:

```powershell
kubectl create configmap homepage --from-file=index.html
kubectl get configmap homepage -o yaml
```

Look under `data` in the output. The key is `index.html`, and its value is the HTML content. Kubernetes has stored the contents of the file, not a reference to the Windows file itself. Editing the local file does not automatically update this ConfigMap.

#### Mount the ConfigMap into Apache

Apache serves files from `/usr/local/apache2/htdocs` inside this image. We want to mount our configuration there so Apache serves our page instead of the original one.

```text
Windows index.html
       |
       v
ConfigMap: homepage
       |
       v
Volume mounted at /usr/local/apache2/htdocs
       |
       v
Apache serves the supplied index.html
```

Keep the original manifest and create a working copy:

```powershell
Copy-Item .\lab3web.yaml .\lab3webconfigmap.yaml
```

Close `index.html` and the original YAML editor tab. Open `lab3webconfigmap.yaml` to the side and update it to match the following (additional generated fields can remain):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab3web
  name: lab3web
spec:
  replicas: 3
  selector:
    matchLabels:
      app: lab3web
  template:
    metadata:
      labels:
        app: lab3web
    spec:
      containers:
      - image: httpd:2.4
        imagePullPolicy: Never
        name: httpd
        volumeMounts:
        - name: homepage
          mountPath: /usr/local/apache2/htdocs
          readOnly: true
      volumes:
      - name: homepage
        configMap:
          name: homepage
```

As with `emptyDir`, the volume is declared at Pod level and mounted into the container. This time the volume gets its contents from a ConfigMap. The key becomes a filename. Mounting the volume at the document root hides the original contents at that path while the mount is present.

Notice that we kept the same Deployment name, selector and Pod labels. We will update the existing Deployment rather than delete and recreate it. This uses the rolling update mechanism introduced in Lab 1; the Service continues to select the same group of Pods.

```powershell
kubectl apply -f lab3webconfigmap.yaml
kubectl rollout status deployment/lab3web --timeout=120s
```

Test the same Service again:

```powershell
$ip = kubectl get svc lab3web -o jsonpath='{.spec.clusterIP}'
Invoke-QakfHttp "http://$ip"
```

Expected response, or your customised message:

```html
<html><body><h1>Welcome to my home page!</h1></body></html>
```

**Checkpoint:** The Service should return your own page. You have changed what the application serves without building a new container image. Keep the Deployment, Service and ConfigMap for now; we will clean up at the end of the lab.

### Task 3 – Configure development and production differently

In Lab 2 the frontend displayed its namespace using the Downward API. Now we will use a ConfigMap to supply an environment-specific value to the same image.

Our frontend reads an environment variable called `COLOUR`. We want development to use purple and production to use green. Both namespaces can contain a ConfigMap named `settings`, because ConfigMaps are namespaced resources.

```powershell
kubectl create configmap settings --from-literal=colour=purple -n development
kubectl create configmap settings --from-literal=colour=green -n production
```

Inspect the two ConfigMaps:

```powershell
kubectl get configmap settings -n development -o yaml
kubectl get configmap settings -n production -o yaml
```

Observe that the key `colour` is the same but the value differs. The spelling and capitalisation matter: our application expects the environment variable `COLOUR`, while our ConfigMap key is `colour`.

#### Reuse the frontend manifest

Make a copy of the file from Lab 2:

```powershell
Copy-Item .\lab2frontend.yaml .\lab3frontend.yaml
```

Open `lab3frontend.yaml` to the side. Rename the Deployment and all its `app` labels/selectors from `lab2frontend` to `lab3frontend`. Add the `COLOUR` environment variable alongside `NAMESPACE`.

Compare your file with this example:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab3frontend
  name: lab3frontend
spec:
  replicas: 1
  selector:
    matchLabels:
      app: lab3frontend
  template:
    metadata:
      labels:
        app: lab3frontend
    spec:
      containers:
      - image: qakf/sfe:v1
        imagePullPolicy: Never
        name: sfe
        env:
        - name: NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        - name: COLOUR
          valueFrom:
            configMapKeyRef:
              name: settings
              key: colour
```

If you completed the optional stretch in Lab 2, you can retain the existing `POD_NAME` and `NODE_NAME` environment variables.

`configMapKeyRef` instructs Kubernetes to read a specific key from the named ConfigMap in the Pod's own namespace. We do not hard-code purple or green into the Deployment. The same manifest can therefore be used in both environments.

Apply it twice:

```powershell
kubectl apply -f lab3frontend.yaml -n development
kubectl apply -f lab3frontend.yaml -n production
kubectl rollout status deployment/lab3frontend -n development --timeout=120s
kubectl rollout status deployment/lab3frontend -n production --timeout=120s
```

Create a Service in each namespace, following the pattern from Lab 2:

```powershell
kubectl expose deployment lab3frontend --port=8080 --type=NodePort -n development
kubectl expose deployment lab3frontend --port=8080 --type=NodePort -n production
kubectl get services -A
```

Find the two `lab3frontend` Services in the output. Their dynamically assigned NodePorts are not mapped directly to Windows. As in Lab 2, we will use temporary port forwarding for the browser tests.

#### Compare the two environments

Click the **+** icon in the VS Code terminal pane to open another PowerShell terminal. Run:

```powershell
kubectl -n development port-forward svc/lab3frontend 8081:8080
```

Leave it running. Open another terminal using **+** and run:

```powershell
kubectl -n production port-forward svc/lab3frontend 8082:8080
```

Leave this running too. In your browser open `http://localhost:8081` and `http://localhost:8082` in separate tabs.

Expected observations:

| Environment | Namespace displayed | Colour |
|---|---|---|
| Development | development | Purple |
| Production | production | Green |

Other values may be unknown at this stage. The backend is not connected yet.

You can also inspect the injected environment variable from your original lab terminal:

```powershell
kubectl exec -n development deploy/lab3frontend -- printenv COLOUR
kubectl exec -n production deploy/lab3frontend -- printenv COLOUR
```

Expected values are `purple` and `green` respectively.

**Checkpoint:** Both pages should respond and reflect their respective settings. If a Pod fails to start, check its events with `kubectl describe pod` and confirm that the ConfigMap and key exist in the correct namespace.

A ConfigMap value supplied through an environment variable is read when the container starts. Changing the ConfigMap alone does not update that environment variable in an already running container; a replacement Pod is needed. Mounted ConfigMap files have different update behaviour.

Stop both port-forward commands using **Ctrl+C** in their respective terminals. Keep those terminals available for Task 4. Return to your original lab terminal.

Optional stretch: create a `test` namespace, supply a third colour using a ConfigMap named `settings`, apply the same manifest and expose it as a Service. Use port forwarding on local port 8083 to verify it. Stop the forward and delete the `test` namespace when finished so it does not affect later exercises.

## 3.3 – Secrets

### Task 4 – Supply a Secret as files

ConfigMaps are suitable for ordinary settings, but passwords, tokens and other sensitive values should be handled separately. Kubernetes provides a resource called a Secret for this purpose.

A Secret is not automatically a secure vault: its values are normally represented using base64 encoding in API output, which is not encryption. Access controls, encryption at rest and appropriate handling are important in real environments. Use only the fictional training values in this exercise, never a real password.

Our frontend can read a password from a file at `/data/password`. We will use a Secret volume to supply that file, using a different value in each namespace.

#### Create the Secrets

```powershell
kubectl create secret generic secrets --from-literal=password=MySecretPhrase -n development
kubectl create secret generic secrets --from-literal=password=ReallySecret -n production
```

```powershell
kubectl get secret secrets -n development
kubectl get secret secrets -n production
```

Both Secrets should be of type `Opaque` with one data entry. We have used the same name and key in both namespaces, but different values. As with ConfigMaps, the Pod accesses the Secret in its own namespace.

#### Mount the Secret

Reopen `lab3frontend.yaml` if necessary. Edit the existing manifest rather than creating a differently named Deployment. Add the Secret volume and mount, and make sure the existing `COLOUR` and `NAMESPACE` variables remain. Also add the Downward API variables `NODE_NAME` and `POD_NAME` if you did not already add them in Lab 2.

Compare your complete manifest with the following:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab3frontend
  name: lab3frontend
spec:
  replicas: 1
  selector:
    matchLabels:
      app: lab3frontend
  template:
    metadata:
      labels:
        app: lab3frontend
    spec:
      containers:
      - image: qakf/sfe:v1
        imagePullPolicy: Never
        name: sfe
        env:
        - name: COLOUR
          valueFrom:
            configMapKeyRef:
              name: settings
              key: colour
        - name: NAMESPACE
          valueFrom:
            fieldRef:
              fieldPath: metadata.namespace
        - name: NODE_NAME
          valueFrom:
            fieldRef:
              fieldPath: spec.nodeName
        - name: POD_NAME
          valueFrom:
            fieldRef:
              fieldPath: metadata.name
        volumeMounts:
        - name: secret-volume
          mountPath: /data
          readOnly: true
      volumes:
      - name: secret-volume
        secret:
          secretName: secrets
```

The Secret volume exposes each key as a file. Our `password` key therefore becomes `/data/password` inside the container. The mount is read-only. The application can read the file without the password being embedded in the Deployment manifest or container image.

```text
Secret: secrets               Frontend Pod
+-----------------+           +-----------------------+
| key: password   | --------> | /data/password        |
| value: ...      |           | Application reads file|
+-----------------+           +-----------------------+
```

Allow Auto Save to finish and apply the updated manifest in both environments:

```powershell
kubectl apply -f lab3frontend.yaml -n development
kubectl apply -f lab3frontend.yaml -n production
kubectl rollout status deployment/lab3frontend -n development --timeout=120s
kubectl rollout status deployment/lab3frontend -n production --timeout=120s
```

This changes the Pod template, so Kubernetes replaces the frontend Pods through a rolling update. Our existing Services still select the frontend Pods; there is no need to recreate them.

#### Verify the mounted data

In the original lab terminal, run:

```powershell
kubectl exec -n development deploy/lab3frontend -- cat /data/password
kubectl exec -n production deploy/lab3frontend -- cat /data/password
```

The development Pod should return `MySecretPhrase` and the production Pod should return `ReallySecret`. These are deliberately fictional values. In real applications you should avoid printing secrets to terminals, logs or web pages.

Return to the development port-forward terminal and use the **Up Arrow** to recall its previous command, then press Enter:

```powershell
kubectl -n development port-forward svc/lab3frontend 8081:8080
```

Repeat in the production port-forward terminal:

```powershell
kubectl -n production port-forward svc/lab3frontend 8082:8080
```

Refresh the two browser tabs. Observe that the earlier colour and namespace configuration remains in place, and inspect the Pod name, node name and password-related information displayed by the training frontend. The application is deliberately designed for observation; displaying secrets in a real frontend would be inappropriate.

**Checkpoint:** Both applications should respond, the colour and namespace should still be correct, and the mounted file should contain the expected fictional password in each environment.

Optional stretch: repeat this configuration in a temporary `test` namespace using its own `settings` ConfigMap and `secrets` Secret. Use local port 8083 for forwarding. Stop the forward and delete the temporary namespace when finished.

### Task 5 – Clean up

We have finished our experiments with volumes, configuration and Secrets. We will retain the environment-specific settings for the next lab, but remove the temporary applications and web server.

In VS Code, stop each port-forward terminal using **Ctrl+C**, then close those terminals using their trash can icons. Keep your original lab terminal open.

Run each command from your original terminal:

```powershell
kubectl delete deployment lab3frontend -n development
kubectl delete service lab3frontend -n development
```

```powershell
kubectl delete deployment lab3frontend -n production
kubectl delete service lab3frontend -n production
```

```powershell
kubectl delete deployment lab3web
kubectl delete service lab3web
kubectl delete configmap homepage
```

The `homepage` ConfigMap was only used for the temporary Apache exercise and is no longer needed. Do not delete the `settings` ConfigMaps or `secrets` Secrets from development and production.

Verify the resulting state:

```powershell
kubectl get pods,rs,deploy,svc -n default
kubectl get pods,rs,deploy,svc -n development
kubectl get pods,rs,deploy,svc -n production
```

There should be no application workloads left from this lab. In the default namespace, the built-in `kubernetes` Service must remain.

```powershell
kubectl get configmap settings -n development
kubectl get configmap settings -n production
kubectl get secret secrets -n development
kubectl get secret secrets -n production
```

**Important:** Keep both namespaces, both `settings` ConfigMaps, both `secrets` Secrets and your working files in the course root. In particular, `lab3frontend.yaml` contains the final configured frontend specification. Keep the cluster, platform services and original terminal running.

## Lab complete

You have now separated application code from runtime configuration. The same frontend image can run in different environments with different settings and credentials. You have also seen that temporary volume data has a lifetime tied to the Pod, and that Kubernetes can supply configuration and Secret data as files or environment variables.

| Mechanism | What we used it for |
|---|---|
| `emptyDir` | Temporary writable storage for the key/value store |
| ConfigMap volume | Custom Apache home page |
| ConfigMap environment variable | Environment-specific frontend colour |
| Secret volume | Environment-specific fictional password |
| Downward API | Namespace, Pod name and node name |

We now have the configuration building blocks for our multi-tier application. In Lab 4 we will focus on connecting the frontend and backend and making the frontend accessible to users.

### Prepare for Lab 4

1. Allow Auto Save to finish, then close any remaining file editor tabs using their **X** icons. Do not delete the files.
2. Restore Explorer if it is hidden using the files icon.
3. Close the Lab 3 preview, expand `labs04`, right-click `lab4.md` and select **Open Preview**.
4. Wait for your instructor before beginning Lab 4.

---

© QA Michael Coulling-Green
