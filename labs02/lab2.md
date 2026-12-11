# Lab 2 – Kubernetes Basics

In Lab 1 you used Pods, ReplicaSets, Deployments and Services. In this lab you will explore how Kubernetes identifies groups of resources, manages application updates and separates applications into different environments.

## What you will learn

- Use labels and selectors to identify groups of Pods.
- Observe how changing a label affects a ReplicaSet.
- Pause, resume and undo a rolling update.
- Deploy the same application into two namespaces and access each separately.

## Preparing your workspace

Keep this lab open in Preview and your PowerShell terminal visible. When opening YAML files, use **Open to the Side** as in Lab 1. Click the Explorer (files) icon to hide or restore the Explorer pane. Auto Save should already be enabled; allow a moment for edits to be saved before using a manifest.

Run the following command:

```powershell
kubectl config current-context
```

The result should be `kind-qakf`. Continue using the terminal from Lab 1, with `C:\qakf-kind` as your working folder. If necessary, return to it using `Set-Location C:\qakf-kind`. If the context is incorrect, ask your instructor before continuing.

## 2.1 – Working with Labels

### Task 1 – Confuse a ReplicaSet

A **label** is a key and value attached to a Kubernetes resource, such as `app=hello`. A **selector** identifies resources with matching labels. A ReplicaSet uses a selector to identify the Pods it should manage.

You will change the label of a running Pod and observe how the ReplicaSet responds.

In Explorer, locate `rs.yaml` in the course root. You created this file in Lab 1. Open it to the side and update its contents to match that shown below (its should just be a version change from v2 back to v1):

```yaml
apiVersion: apps/v1
kind: ReplicaSet
metadata:
  name: hello
  labels:
    app: hello
spec:
  replicas: 3
  selector:
    matchLabels:
      app: hello
  template:
    metadata:
      labels:
        app: hello
    spec:
      containers:
      - name: hello-world
        image: qakf/sbe:v1
        imagePullPolicy: Never
```

If the file is missing, create `rs.yaml` in the course root using Explorer's New File option, as in Lab 1, and then copy/paste the above content into it.

Notice that the selector and the Pod template both contain `app: hello`. The ReplicaSet will create three Pods with this label.

Run:

```powershell
kubectl create -f rs.yaml
```

```powershell
kubectl get pods --show-labels
```

Repeat the second command until all three Pods are Running and Ready (`1/1`). Your Pod names will differ from this example:

```text
NAME          READY   STATUS    LABELS
hello-5s5pd   1/1     Running   app=hello
hello-qbqsm   1/1     Running   app=hello
hello-s6k9l   1/1     Running   app=hello
```

Choose one of your Pods and make a note of its full name. Run the following command, replacing `POD-NAME` with that name. Remember the command history and arrow-key editing technique from Lab 1 if the command executes before you replace the placeholder.

```powershell
kubectl label pod POD-NAME app=quarantined --overwrite
```

The `--overwrite` option allows you to change the existing value of the `app` label. The Pod itself has not been deleted.

Run:

```powershell
kubectl get pods --show-labels
```

```powershell
kubectl get rs
```

Repeat the commands if necessary. You should eventually see four Pods: three labelled `app=hello` and one labelled `app=quarantined`. The ReplicaSet still wants three matching Pods, so it creates a replacement and releases ownership of the relabelled Pod.

Delete the ReplicaSet:

```powershell
kubectl delete rs hello
```

```powershell
kubectl get pods --show-labels
```

Once deletion has completed, the quarantined Pod should remain. It is no longer managed by the ReplicaSet, so deleting the ReplicaSet does not delete it.

Delete that Pod, using its actual name:

```powershell
kubectl delete pod POD-NAME
```

```powershell
kubectl get pods
```

**Checkpoint:** There should be no Pods in the default namespace. If the results differ, ask your instructor before continuing.

### Task 2 – Add custom labels

Labels are not limited to application names. Organisations can use labels to identify ownership, environments or other useful information. You will use an `owner` label to find Pods belonging to two different Deployments.

Generate a Deployment manifest without creating the Deployment yet:

```powershell
kubectl create deployment lab02 --image=httpd:2.4 --replicas=3 --dry-run=client -o yaml > lab2dep.yaml
```

Close `rs.yaml` and open `lab2dep.yaml` from the course root in your file editor pane. 

Add the `owner` label to the Pod template's labels. 

Use the value `glorfindel` for this exercise, or choose your own short name without spaces and use it consistently throughout this task.

Also add `imagePullPolicy: Never` next to the container image. The relevant manifest should look like this (additional generated fields can remain):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab02
  name: lab02
spec:
  replicas: 3
  selector:
    matchLabels:
      app: lab02
  template:
    metadata:
      labels:
        app: lab02
        owner: glorfindel
    spec:
      containers:
      - image: httpd:2.4
        imagePullPolicy: Never
        name: httpd
```

Generate the second Deployment manifest:

```powershell
kubectl create deployment lab02second --image=nginx:1.28 --replicas=3 --dry-run=client -o yaml > lab2dep2.yaml
```

Open `lab2dep2.yaml`. Add the same owner label and image pull policy. Compare your changes with this example:

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab02second
  name: lab02second
spec:
  replicas: 3
  selector:
    matchLabels:
      app: lab02second
  template:
    metadata:
      labels:
        app: lab02second
        owner: glorfindel
    spec:
      containers:
      - image: nginx:1.28
        imagePullPolicy: Never
        name: nginx
```

Create both Deployments:

```powershell
kubectl create -f lab2dep.yaml
```

```powershell
kubectl create -f lab2dep2.yaml
```

```powershell
kubectl get deployments
```

Wait until both Deployments show `3/3` Ready. Now find all Pods with your owner label. If you chose a different owner value, replace `glorfindel` in the following commands.

```powershell
kubectl get pods --selector=owner=glorfindel
```

The shorter `-l` option does the same thing:

```powershell
kubectl get pods -l owner=glorfindel --show-labels
```

You should see six Pods, three from each Deployment. Their `app` labels differ, but their `owner` labels match. This is how labels allow you to group resources independently of the controllers that manage them.

Clean up both Deployments:

```powershell
kubectl delete deployment lab02 lab02second
```

```powershell
kubectl get pods
```

Wait until the Pods are removed before continuing. 

Close both YAML files.

## 2.2 – Updating and rolling back Deployments

### Task 3 – Observe a rolling update

A rolling update gradually replaces Pods running an older application version with Pods running a newer version. You will pause an update, inspect its progress, resume it and finally roll back to the original version.

Generate a Deployment manifest with five replicas of the version 1 backend:

```powershell
kubectl create deployment lab2backend --image=qakf/sbe:v1 --replicas=5 --dry-run=client -o yaml > lab2backend.yaml
```

Open `lab2backend.yaml` and add `minReadySeconds: 30` under the Deployment's `spec`, at the same indentation as `replicas`. Also set the container's image pull policy to `Never` and check that the container name is `sbe`.

Compare your manifest with this example (additional generated fields can remain):

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab2backend
  name: lab2backend
spec:
  replicas: 5
  minReadySeconds: 30
  selector:
    matchLabels:
      app: lab2backend
  template:
    metadata:
      labels:
        app: lab2backend
    spec:
      containers:
      - image: qakf/sbe:v1
        imagePullPolicy: Never
        name: sbe
```

`minReadySeconds` requires a new Pod to remain Ready for 30 seconds before Kubernetes counts it as available. This slows the rollout for observation without introducing additional infrastructure.

Create the Deployment:

```powershell
kubectl create -f lab2backend.yaml
```

```powershell
kubectl rollout status deployment/lab2backend --timeout=180s
```

Wait for the successful rollout message before proceeding.

```powershell
kubectl get pods,rs,deploy -o wide
```

You should see five Ready Pods and a ReplicaSet using version 1 of the backend image.

Start the update and pause it immediately afterwards. The `&&` joins two commands in PowerShell 7: the second runs only if the first succeeds.

```powershell
kubectl set image deployment/lab2backend sbe=qakf/sbe:v2 && kubectl rollout pause deployment/lab2backend
```

```powershell
kubectl get pods,rs,deploy -o wide
```

Look at the ReplicaSets and their `IMAGES` column. If the new ReplicaSet has already been created, you may see both versions running. If the pause took effect before the new ReplicaSet was created, you may see only version 1; this is also a valid result. Do not attempt to force a particular Pod count.

By default, the Deployment uses a rolling update with `maxSurge: 25%` and `maxUnavailable: 25%`. For five replicas, Kubernetes rounds the surge up to two and unavailability down to one. During an active rollout it can therefore temporarily have up to seven non-terminating Pods and aims to maintain at least four available Pods. Ready and available are not necessarily the same while `minReadySeconds` is in use.

Resume the rollout:

```powershell
kubectl rollout resume deployment/lab2backend
```

Immediately run:

```powershell
kubectl get rs --watch
```

The watch command continues running and displays changes as they occur. Observe the new ReplicaSet increasing and the old ReplicaSet decreasing. When the new ReplicaSet has five Ready Pods and the old one has zero desired replicas, click inside the terminal and press **Ctrl+C** to stop watching. This does not stop the application or delete anything.

Confirm the rollout has completed:

```powershell
kubectl rollout status deployment/lab2backend --timeout=180s
```

```powershell
kubectl get rs -o wide
```

The version 2 ReplicaSet should now have five replicas. The version 1 ReplicaSet remains with zero replicas, allowing Kubernetes to restore that version.

Undo the rollout:

```powershell
kubectl rollout undo deployment/lab2backend
```

```powershell
kubectl rollout status deployment/lab2backend --timeout=180s
```

```powershell
kubectl get rs,deploy -o wide
```

**Checkpoint:** The Deployment should have five Ready and available replicas using `qakf/sbe:v1`. The version 2 ReplicaSet should have zero desired replicas. If a rollout fails or times out, ask your instructor. Keep this Deployment running until the final cleanup.

## 2.3 – Working with Namespaces

### Task 4 – Separate development and production

A namespace provides a logical grouping of resources within a Kubernetes cluster. Two teams or environments can use resources with identical names in different namespaces. A namespace alone does not provide network isolation or enforce security permissions.

Create the two namespaces using these exact names, as they will be used again in later labs:

```powershell
kubectl create namespace development
```

```powershell
kubectl create namespace production
```

```powershell
kubectl get namespaces
```

You should see both namespaces with a status of Active. If either already exists, confirm it with the last command and ask your instructor if you are unsure whether it is safe to reuse.

Generate the frontend Deployment manifest:

```powershell
kubectl create deployment lab2frontend --image=qakf/sfe:v1 --dry-run=client -o yaml > lab2frontend.yaml
```

Close `lab2backend.yaml` and open `lab2frontend.yaml`. Add `imagePullPolicy: Never` and the `env` section shown below to the container definition. The `env` section must be at the same indentation as `image` and `name`.

```yaml
apiVersion: apps/v1
kind: Deployment
metadata:
  labels:
    app: lab2frontend
  name: lab2frontend
spec:
  replicas: 1
  selector:
    matchLabels:
      app: lab2frontend
  template:
    metadata:
      labels:
        app: lab2frontend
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
```

An environment variable supplies a value to an application when it runs. Here Kubernetes supplies the Pod's own namespace through `fieldRef`, rather than us writing a fixed value into the manifest. This is an example of the Kubernetes **Downward API**.

Apply the same file in both namespaces:

```powershell
kubectl apply -f lab2frontend.yaml --namespace development
```

```powershell
kubectl apply -f lab2frontend.yaml -n production
```

`-n` is shorthand for `--namespace`. Neither command changes the terminal's default namespace.

```powershell
kubectl get pods -n development
```

```powershell
kubectl get pods -n production
```

Wait for both Pods to be Ready (`1/1`). You have deployed the same application with the same Deployment name in two separate namespaces.

### Task 5 – Access both applications

Create a NodePort Service for each frontend. The application listens on port 8080.

```powershell
kubectl expose deployment lab2frontend --port=8080 --type=NodePort -n development
```

```powershell
kubectl expose deployment lab2frontend --port=8080 --type=NodePort -n production
```

```powershell
kubectl get services --all-namespaces
```

Find the two `lab2frontend` Services. Notice that each has a namespace and its own allocated NodePort, shown after the colon in the `PORT(S)` column.

In our training environment, the dynamically allocated NodePorts are not mapped directly to the Windows desktop. Instead, you will use **port forwarding** to access each Service from your browser. This creates a temporary connection from a port on your desktop to a Pod selected by the Service. It is separate from the NodePort mechanism.

In the VS Code terminal pane, click the **+** icon to open another PowerShell terminal. Run:

```powershell
kubectl -n development port-forward svc/lab2frontend 8081:8080
```

Expected output includes `Forwarding from 127.0.0.1:8081 -> 8080`. The command remains running; you will not see a new prompt. Leave it running.

Click the **+** icon again to open a third terminal. Run:

```powershell
kubectl -n production port-forward svc/lab2frontend 8082:8080
```

Leave this command running too. You can switch between the terminals by clicking their entries in the terminal pane. Keep your original lab terminal available.

Open your browser and enter `http://localhost:8081` in the address bar. The frontend should display the namespace `development`.

Open another browser tab and enter `http://localhost:8082`. The frontend should display `production`.

The application image and manifest are identical in both environments, but the namespace value displayed differs because Kubernetes supplies it at runtime. Other fields may display `unknown` at this stage.

**Checkpoint:** Both pages should respond and display their respective namespaces. If forwarding reports a port conflict or a page does not respond, ask your instructor before proceeding.

### Optional stretch exercises

If you have time, try either or both of the following exercises. Otherwise, proceed to Task 6.

**Stretch 1 – Add a test environment**

Create a namespace named `test`, deploy `lab2frontend.yaml` into it, and expose the Deployment as a NodePort Service, following the pattern from Tasks 4 and 5. Use another terminal to forward local port 8083 to Service port 8080, then open `http://localhost:8083` and check that the page displays `test`.

Stop this additional forward using Ctrl+C. Delete the resources you created for this stretch exercise:

```powershell
kubectl delete service lab2frontend -n test
```

```powershell
kubectl delete deployment lab2frontend -n test
```

If you created the `test` namespace solely for this exercise and it contains no other lab resources, remove it as well:

```powershell
kubectl delete namespace test
```

**Stretch 2 – Display Pod and node names**

The frontend also accepts environment variables named `POD_NAME` and `NODE_NAME`. 

Use the same `valueFrom` and `fieldRef` pattern to populate them with the Pod name (`metadata.name`) and the node name (`spec.nodeName`). 

Add both variables to the existing `env` list in `lab2frontend.yaml`.

Apply your changes to development and production using the commands from Task 4. Wait for each Deployment's rollout to finish. 

An existing port-forward session will end when its Pod is replaced.

In each port-forward terminal simply use your up-arrow to recall the previous command and press Enter.

Refresh your browser pages and check the displayed values. 


### Task 6 – Clean up

Return to VS Code. 

Select each port-forward terminal in turn, click inside it and press **Ctrl+C** to stop forwarding. 

Close these terminals using the trash can icon for each selected terminal, taking care not to close your original lab terminal.

Select your original PowerShell terminal. Delete only the application resources created during this lab:

```powershell
kubectl delete deployment lab2backend
```

```powershell
kubectl delete service lab2frontend -n development
```

```powershell
kubectl delete service lab2frontend -n production
```

```powershell
kubectl delete deployment lab2frontend -n development
```

```powershell
kubectl delete deployment lab2frontend -n production
```

Verify the cleanup:

```powershell
kubectl get pods,rs,deploy,svc
```

```powershell
kubectl get pods,rs,deploy,svc -n development
```

```powershell
kubectl get pods,rs,deploy,svc -n production
```

After deletion completes, there should be no application resources created by this lab in these namespaces. The built-in `kubernetes` Service in the default namespace must remain.

**Important:** Keep the `development` and `production` namespaces, your YAML files, the running cluster and the original terminal. Later labs will use this environment.

```powershell
kubectl get namespaces
```

Confirm that both namespaces are still Active.

Close any open yaml files.

## Lab complete

You have explored how labels and selectors determine resource relationships, how Deployments manage rolling updates and rollbacks, and how namespaces allow applications to be organised separately.

### Open Lab 3

In Explorer, expand the `labs03` folder (restore Explorer using the files icon if necessary). Right-click `lab3.md` and select **Open Preview**. Leave the preview open and let your instructor know you have finished. Wait for their instructions before beginning Lab 3.

---

© QA Michael Coulling-Green
