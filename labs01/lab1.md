# Lab 1 – Kubernetes Essentials

## Our destination – a working multi-tier application

Imagine a user opening a web application in a browser. The part they see and interact with is the **frontend**. Behind it is a **backend**, which provides information or performs the work the frontend requests. These are two tiers of the same application, each of which can be deployed and updated independently.

By the end of this course, you will have deployed, connected and configured these two application tiers on Kubernetes, and explored how to operate and secure them. You will also see how the same application can run in separate development and production environments.

The following is a simplified view of our destination. You do not need to understand every Kubernetes component yet.

```text
User's browser
      |
      v
Frontend (user interface)
      |
      v
Backend (application logic)
```

Our application images are already available in your training environment:

| Image | Role in our application |
|---|---|
| `qakf/sbe:v1` | Simple backend, version 1 |
| `qakf/sbe:v2` | Simple backend, version 2 |
| `qakf/sfe:v1` | Simple frontend |

We will begin with the backend because it is a small, easy-to-test component. Later, the frontend will call the backend instead of us testing the backend directly.

### Where are we on our journey?

| Lab | What it contributes |
|---|---|
| 0 | Prepare your workspace. |
| 1 (this lab) | Run the backend, maintain copies, update it and give it a stable access point. |
| 2 | Organise workloads, control updates and separate development from production. |
| 3 | Provide configuration, sensitive information and storage. |
| 4 | Connect the frontend and backend and make the frontend accessible to users. |
| 5 | Explore additional ways to deploy and operate workloads. |
| 6 | Explore how to secure Kubernetes workloads and their communication. |

We will use some temporary resources to learn individual concepts and remove them when finished. The skills and configuration files build towards our destination; not every practice resource will become part of the final application.

## What you will learn

- Run an application in a Pod.
- Create and edit Kubernetes configuration files (manifests).
- Use a ReplicaSet to maintain multiple copies of an application.
- Use a Deployment to manage application updates.
- Access an application through a Service.

## Preparing your workspace

In this lab you will read instructions, edit files and run commands. VS Code allows you to keep all three visible at the same time.

Later, when you need to open a YAML file for the first time, right-click that file in Explorer and select **Open to the Side**. This keeps your lab instructions visible while you work on the file in a separate editor pane.

Keep your PowerShell terminal open at the bottom of the window.

To make more room, click the **Explorer (files) icon** at the top of the vertical toolbar on the far left of VS Code. This hides the Explorer pane when it is open and selected. Click the same icon again to restore it when you need to open or create a file.

![Illustration of the VS Code workspace showing the Explorer icon, file editor, lab preview and PowerShell terminal](../diagrams/vscode-workspace.png)

The illustration shows an example layout; your preview and file editor may be the other way round. You can drag the dividing lines between the panes to make them larger or smaller. Once both panes are open, click the file editor pane before opening another file normally from Explorer.

Continue using the command execution method introduced in Lab 0. Auto Save should already be enabled. After editing a file, allow a moment for the changes to be saved before running the next command.

**Keeping your workspace tidy:** When you have finished working with a file, click the **X** on its editor tab to close it. Closing a file does not delete it. Allow Auto Save to finish before closing an edited file. Keep the current lab preview and PowerShell terminal open. You can reopen any file from Explorer when needed.

## Meet your Kubernetes cluster

Kubernetes helps run and manage containerised applications. A container packages an application with the software it needs to run. A Kubernetes *cluster* is the environment that manages those applications.

We communicate with Kubernetes using a command-line tool called `kubectl`. You will use it throughout the course. The tool sends requests to Kubernetes and displays the results in your terminal.

Before asking Kubernetes to do anything, we should check that the tool is pointing at the correct cluster.

Run the following command:

```powershell
kubectl config current-context
```

Expected response:

```text
kind-qakf
```

What did you just do? You asked kubectl to display its current *context*. A context is a named set of connection settings identifying which cluster and credentials to use, and optionally which namespace to work in.

Your context has been configured for you. `kind-qakf` identifies the training environment.

**Checkpoint:** If you see anything other than `kind-qakf`, or receive an error, stop and contact your instructor. Do not switch contexts yourself or continue with the lab.

### Identify the machines that will run our application

A Kubernetes cluster is made up of machines called *nodes*. Your training cluster has three nodes. One is the control plane node, which hosts the components that manage the cluster. The other two are worker nodes, where applications will normally run.

Run the following command:

```powershell
kubectl get nodes
```

Notice that the command begins with `kubectl`, followed by `get` (ask for information), then `nodes` (the type of resource you want to see).

You should see something similar to this:

```text
NAME                 STATUS   ROLES           AGE   VERSION
qakf-control-plane   Ready    control-plane   10m   v1.35.0
qakf-worker          Ready    <none>          10m   v1.35.0
qakf-worker2         Ready    <none>          10m   v1.35.0
```

Read across each row. `NAME` identifies the node; `STATUS` tells you whether Kubernetes considers it Ready; `ROLES` identifies any displayed role label; `AGE` is how long the node object has existed; `VERSION` is its Kubernetes software version. `<none>` is normal for the workers here: they have no explicit role label displayed.

Your ages will differ from this example. You do not need to reproduce the exact output.

**Checkpoint:** All three nodes should be listed and each should show `Ready`. If not, stop and ask your instructor.

### Where will our application run?

A namespace is a named area within a cluster used to organise resources. For this lab we will work in the `default` namespace. We will explore separate environments in Lab 2.

Run:

```powershell
kubectl get pods -n default
```

A Pod is the unit in which Kubernetes runs containers. On a fresh training environment, expect `No resources found in default namespace.` This is not an error: we have not deployed our backend yet. If you see unexpected workloads, ask your instructor before continuing.

## 1.1 – Pods, ReplicaSets and Deployments

### Task 1 – Run your first Pod

A container image contains an application and the files it needs to run. A container is a running instance of an image. Kubernetes runs containers inside **Pods**, its smallest deployable units. Our first Pod will contain one container running a simple web application (the back-end service).

The application images have already been prepared on your training cluster. You will use version 1, named `qakf/sbe:v1`.

Run the following command:

```powershell
kubectl run simple --image=qakf/sbe:v1 --image-pull-policy=Never
```

Expected response:

```text
pod/simple created
```

`simple` is the name we have chosen for the Pod. The image pull policy `Never` tells Kubernetes to use the image already available on the node instead of downloading it.

Run the following command:

```powershell
kubectl get pods -o wide
```

Example output (some columns omitted):

```text
NAME     READY   STATUS    RESTARTS   AGE   IP           NODE
simple   1/1     Running   0          15s   10.244.1.3   qakf-worker
```

The IP address and node may differ on your cluster. The `-o wide` option displays additional information. Look for `READY` of `1/1` and `STATUS` of `Running`. If the Pod is still starting, repeat the command. If it does not become ready, ask your instructor.

#### Communicate with the application

A running Pod is a good start, but it does not prove that the application responds to requests. Let's test our backend directly, in much the same way that our frontend will eventually request information from it.

The backend listens on port 8080. Its Pod IP address is internal to Kubernetes. We have supplied a small PowerShell helper that sends requests from inside the cluster. Load it into your terminal now; this is a training convenience, not a Kubernetes command you need to memorise.

Run the following command exactly as shown:

```powershell
. .\environment\Use-QAKF.ps1
```

There is a dot followed by a space at the start of the command, then another dot followed by a backslash. This PowerShell technique is called *dot-sourcing*. It loads the helper into the terminal you are currently using. You do not need to understand the script itself.

The script also checks the training environment and sets its working Kubernetes namespace to `default`. Look for this confirmation message:

```text
QAKF HTTP helper loaded. Run kubectl config current-context before each lab.
```

To check that the helper is available, run:

```powershell
Get-Command Invoke-QakfHttp
```

You should see a result identifying `Invoke-QakfHttp` as a Function. We will use it in the next step.

Keep this terminal open for subsequent labs. If you open a new terminal, run the same helper-loading command from the course root. If the helper reports an error, ask your instructor.

We can now obtain the address of our backend.

Run the following command:

```powershell
$ip = kubectl get pod simple -o jsonpath='{.status.podIP}'
```

This extracts the Pod's IP address and stores it in a PowerShell variable named `$ip`. No output is expected. To display the stored value, run:

```powershell
$ip
```

Now send the HTTP request:

```powershell
Invoke-QakfHttp "http://${ip}:8080"
```

Expected response (wording or punctuation may vary):

```text
I am the backend service. I'm version 1!
```

**Observe:** The response identifies the backend as version 1. This is the information our frontend will eventually display. Notice the difference between a Pod being Running and the application actually responding to a request.

**Checkpoint:** You have created a Pod and communicated with the application running inside it. Keep the `simple` Pod for now. A single Pod is useful for testing, but what happens if it disappears? We will investigate that shortly.

### Task 2 – Create your first YAML manifest

So far you have supplied instructions directly on the command line. Kubernetes also allows you to describe what you want in a configuration file called a **manifest**. We will use YAML, a text format that uses indentation to group related settings.

Run the following command:

```powershell
kubectl run hello --image=qakf/sbe:v1 --image-pull-policy=Never --dry-run=client -o yaml > pod.yaml
```

`--dry-run=client` generates the configuration without creating a Pod. `-o yaml` selects the YAML format and `>` writes the output into a file called `pod.yaml` in your working folder. There may be no terminal output.

If Explorer is hidden, click the **Explorer (files) icon** to show it. Locate `pod.yaml` directly under the course root (`QAKF-KIND`), not inside `labs01`. Right-click `pod.yaml` in Explorer and select **Open to the Side**. You can now read the instructions and examine the file side by side.

Your file should look similar to this:

```yaml
apiVersion: v1
kind: Pod
metadata:
  creationTimestamp: null
  labels:
    run: hello
  name: hello
spec:
  containers:
  - image: qakf/sbe:v1
    imagePullPolicy: Never
    name: hello
    resources: {}
  dnsPolicy: ClusterFirst
  restartPolicy: Always
status: {}
```

| Field | Meaning |
|---|---|
| `apiVersion` | Version of the Kubernetes API used for this resource. |
| `kind` | Type of resource being described. |
| `metadata` | Information identifying the resource, including its name and labels. |
| `spec` | The desired configuration: what we want Kubernetes to run. |
| `status` | Information about the current state of a resource. Here it is empty because nothing was created. |

A label is a key/value pair attached to a resource. You will see why labels matter in the next task. Notice that the container configuration is nested inside `spec`. YAML indentation matters: use spaces, not tabs.

Run the following command to confirm that we have not created another Pod:

```powershell
kubectl get pods
```

Only `simple` should be listed. Keep `pod.yaml` for reference; we will not apply it. Click the **X** on its editor tab to close it.

### Task 3 – Create a ReplicaSet

Our frontend will eventually depend on the backend being available. One backend instance is a potential point of failure. Running several copies gives us alternatives if one instance disappears. A standalone Pod is not automatically replaced if it is deleted. A **ReplicaSet** maintains a specified number of matching Pods, called replicas. We will ask Kubernetes to maintain three copies of our application.

#### Create a new file in VS Code

1. If Explorer is hidden, click the **Explorer (files) icon** to show it. 
2. In Explorer, hover over the folder name `qakf-kind`. Four options should appear, select the first `New file...` to create a new file in the top-level course folder (`QAKF-KIND`), not the `labs01` folder.

Read the next instruction fully before actioning.

3. Type `rs.yaml` and press Enter. An empty file opens in the editor. If it opens in the same pane as the lab preview, close its tab, then right-click `rs.yaml` in Explorer and select **Open to the Side**.
4. Return to the lab preview and use the Copy button on the YAML box below. Click inside the empty `rs.yaml` editor and right-click and select **Paste**.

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

Notice three important sections:

- `replicas: 3` specifies the desired number of Pods.
- `selector` identifies Pods with the label `app: hello`.
- `template` describes the Pods Kubernetes should create, including the same label and the container image.

Unlike a Pod, a ReplicaSet belongs to the `apps/v1` API group/version.

Return to the terminal and run:

```powershell
kubectl create -f rs.yaml
```
Note: This is not `creating` the file rs.yaml, this exists already. This command is telling kubernetes to create resources based on what is in the file.

Expected response:

```text
replicaset.apps/hello created
```

Run:

```powershell
kubectl get pods,rs
```

Example output after the Pods have started:

```text
NAME              READY   STATUS    RESTARTS   AGE
pod/simple        1/1     Running   0          4m
pod/hello-4r2w5   1/1     Running   0          15s
pod/hello-m2hnb   1/1     Running   0          15s
pod/hello-vr7wl   1/1     Running   0          15s

NAME                    DESIRED   CURRENT   READY   AGE
replicaset.apps/hello   3         3         3       15s
```

`rs` is a shorthand for `replicaset`. The three new Pod names are generated automatically. `DESIRED` is how many replicas we requested, `CURRENT` is how many exist and `READY` is how many are ready to use. The original `simple` Pod is separate.

**Checkpoint:** Repeat the command until the ReplicaSet shows three ready replicas. Ask your instructor if this does not happen.

### Task 4 – Observe automatic Pod replacement

Imagine one backend instance is lost while users are accessing our application. Will we need to create another Pod ourselves? Before deleting a Pod, note the three names and predict how many matching Pods will remain once Kubernetes has reacted.

Run:

```powershell
kubectl get pods -l app=hello
```

`-l app=hello` filters the list to Pods with that label. Select one of the three names from your own output.

The next command contains a placeholder, `POD-NAME`. You need to replace this with the actual name of the Pod you selected.

**Tip – Editing a command**

Copying and pasting the command into the terminal may cause it to run before you have changed `POD-NAME`. If this happens, you may see an error because Kubernetes cannot find a Pod with that name.

1. If the command has already executed, press the **Up Arrow** key to recall it. If it has not executed, edit it directly.
2. Use the **Left and Right Arrow** keys to move the cursor to `POD-NAME`.
3. Delete `POD-NAME` and type the actual name of the Pod you want to delete.
4. Press **Enter** to execute the corrected command.

```powershell
kubectl delete pod POD-NAME --wait=false
```

`--wait=false` returns control without waiting for the deletion to finish. Now run:

```powershell
kubectl get pods,rs
```

You may see a Pod terminating and a new one starting, or the replacement may already be running. Repeat the command until three ReplicaSet Pods are ready again. Compare their names with your earlier list.

**What happened?** The ReplicaSet controller detected that the number of matching Pods was below the desired number and requested another Pod. This continuous comparison of desired and actual state is called reconciliation. The original standalone `simple` Pod is unaffected.

### Task 5 – Update the ReplicaSet

Suppose our developers release version 2 of the backend. We want to update the running application without manually replacing every instance. Let's see whether changing the ReplicaSet template is enough. Before applying the change, predict whether the three existing Pods will be replaced.

If not still open, re-open `rs.yaml` from Explorer. Find the line `image: qakf/sbe:v1` and change only `v1` to `v2`. Leave the indentation and `imagePullPolicy: Never` unchanged.

Run:

```powershell
kubectl apply -f rs.yaml
```

You should see a response indicating the ReplicaSet was configured. A warning about a missing last-applied configuration annotation may appear because we originally used `create`; this is expected for this exercise if the apply succeeds.

Run:

```powershell
kubectl get pods -l app=hello -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
```

The command displays each matching Pod's name and container image. Expect all three existing Pods to still use `qakf/sbe:v1`. Updating a ReplicaSet template does not automatically replace existing Pods.

Repeat the deletion exercise in Task 4 using one of the current Pod names. Wait until three replicas are ready, then repeat the image-listing command above. You should now see two v1 Pods and one v2 Pod.

#### Scale the ReplicaSet

Scaling changes the desired number of replicas. Run:

```powershell
kubectl scale rs hello --replicas=0
```

Run:

```powershell
kubectl get pods -l app=hello
```

Repeat until no matching resources remain. Now run:

```powershell
kubectl scale rs hello --replicas=3
```

Run:

```powershell
kubectl get pods,rs
```

Wait until the three ReplicaSet Pods are ready, then check the images again:

```powershell
kubectl get pods -l app=hello -o custom-columns=NAME:.metadata.name,IMAGE:.spec.containers[0].image
```

All three should now use v2. Compare the image column with your earlier results. Scaling to zero removed all three managed backend instances (the separate `simple` test Pod was unaffected). If a frontend depended on this group, it would have had no managed backend instances during that interval. We need a better update mechanism.

### Task 6 – Remove the ReplicaSet

Run:

```powershell
kubectl delete rs hello
```

Run:

```powershell
kubectl get pods
```

Wait until only the original `simple` Pod remains. Deleting the ReplicaSet also removes its managed Pods. Keep `rs.yaml` for Lab 2. We will now use a controller that can manage application updates for us.

Close the `rs.yaml` editor tab if it is still open. Keep the file itself for later exercises.

### Task 7 – Create and update a Deployment

We have discovered that a ReplicaSet maintains the requested number of Pods but does not automatically replace existing Pods when its template changes. Our application needs both replica management and controlled version changes. A **Deployment** manages ReplicaSets and supports rolling updates. Rather than removing every old Pod first, it can gradually replace old application instances with new ones.

Generate a Deployment manifest using the command line:

```powershell
kubectl create deployment hello --image=qakf/sbe:v1 --replicas=3 --dry-run=client -o yaml > dep.yaml
```

Open `dep.yaml` (to the side remember!) from the root folder in Explorer. Notice `kind: Deployment` and the familiar `replicas`, `selector` and `template` fields. Before applying it, add `imagePullPolicy: Never` directly below the image line, using exactly the same indentation as `image`. The container section should resemble:

```yaml
      containers:
      - image: qakf/sbe:v1
        imagePullPolicy: Never
        name: sbe
        resources: {}
```

Keep the generated container name if it differs. This is only an excerpt: do not replace the entire file with it.

Run:

```powershell
kubectl apply -f dep.yaml
```

Run:

```powershell
kubectl rollout status deployment/hello --timeout=120s
```

Expected response after startup:

```text
deployment "hello" successfully rolled out
```

Run:

```powershell
kubectl get pods,rs,deploy
```

Look for the Deployment `hello`, one generated ReplicaSet, and three generated application Pods (plus `simple`). The Deployment should show `3/3` ready. The Deployment manages the ReplicaSet, which manages the Pods.

#### Update the Deployment

Update `dep.yaml`, changing the container image from `qakf/sbe:v1` to `qakf/sbe:v2`, and keep the pull policy unchanged.

Run:

```powershell
kubectl apply -f dep.yaml
```

Run:

```powershell
kubectl rollout status deployment/hello --timeout=120s
```

Run:

```powershell
kubectl get pods,rs,deploy -o wide
```

You should now see two ReplicaSets: one using v1 with zero replicas, and one using v2 with three replicas. The Deployment has performed the replacement automatically, unlike our earlier ReplicaSet exercise.

To see how a previous version can be reused, edit `dep.yaml` back to v1. Run:

```powershell
kubectl apply -f dep.yaml
```

```powershell
kubectl rollout status deployment/hello --timeout=120s
```

```powershell
kubectl get rs -o wide
```

Observe that the previous ReplicaSet is reused. Finally, edit the file back to v2 and run the following commands individually:

```powershell
kubectl apply -f dep.yaml
```

```powershell
kubectl rollout status deployment/hello --timeout=120s
```
```powershell
kubectl get rs -o wide
```


**Checkpoint:** The Deployment must be successfully rolled out with three ready v2 Pods before moving on. If any rollout times out, ask your instructor.

You have finished editing `dep.yaml`. Allow Auto Save to finish, then close its editor tab. Keep the file itself.

## 1.2 – Services

### Task 8 – Make the application accessible

Our backend now has three version 2 instances. Imagine configuring our future frontend with the IP address of one of those Pods. What would happen to that address if the Pod were replaced? Pod IP addresses can change as Pods are replaced. A **Service** provides a stable way to access a group of Pods. A NodePort Service also makes the application available through a port on the Kubernetes nodes.

Try the following command:

```powershell
kubectl expose deployment hello --type=NodePort
```

This is an intentional error exercise. You should see an error similar to:

```text
error: couldn't find port via --port flag or introspection
```

Kubernetes does not know which application port to use because our generated Deployment did not declare a container port. The application listens on 8080, so we can provide this information explicitly.

Run:

```powershell
kubectl expose deployment hello --type=NodePort --port=8080
```

Your training environment has a predefined connection from Windows port 8080 to Kubernetes node port 30080. We need to select this node port for our Service. Run:

```powershell
kubectl patch service hello --type=merge -p '{"spec":{"ports":[{"port":8080,"targetPort":8080,"nodePort":30080}]}}'
```

The patch changes the Service's port settings. You do not need to memorise its syntax.

Run:

```powershell
kubectl get service hello
```

Example output:

```text
NAME    TYPE       CLUSTER-IP     EXTERNAL-IP   PORT(S)          AGE
hello   NodePort   10.96.123.74   <none>        8080:30080/TCP   15s
```

The ClusterIP may differ. The important values are `NodePort` and `8080:30080/TCP`.

Now send an HTTP request from Windows:

```powershell
curl.exe http://127.0.0.1:8080
```

Expected response:

```text
I am the backend service. I'm version 2!
```

Unlike Task 1, this request originates outside Kubernetes. `127.0.0.1` means your own training desktop. The preconfigured port mapping forwards the request to the Service, which directs it to a matching application Pod.

The browser test demonstrates temporary direct access to the backend. In our final application, users will access the frontend, and the frontend will use an internal backend Service instead.

Open the application in your browser:

```powershell
Start-Process http://127.0.0.1:8080
```

You should see the same application response in the browser. Return to VS Code when you are finished.

**Checkpoint:** If the Service does not respond or returns the wrong application version, ask your instructor before cleaning up.

### Task 9 – Clean up

Remove only the resources created in this lab. Keep the cluster and all system components running.

Run each command separately:

```powershell
kubectl delete service hello
```

```powershell
kubectl delete deployment hello
```

```powershell
kubectl delete pod simple
```

Verify the result:

```powershell
kubectl get pods,rs,deploy,svc
```

After deletion completes, you should see no lab Pods, ReplicaSets or Deployments, and only the built-in `kubernetes` Service in the default namespace. Do not delete this Service. Keep `pod.yaml`, `rs.yaml` and `dep.yaml` in the course root for reference and later exercises.

## Lab complete

You have used a Pod to run an application, a ReplicaSet to maintain replicas, a Deployment to manage version changes and a Service to access the application. These are distinct resources that work together.

You have now demonstrated the building blocks that will support both tiers of our application: a Pod runs the application, a ReplicaSet maintains copies, a Deployment manages versions, and a Service provides a stable access point. We have tested the backend directly, but have not yet connected a frontend.

In Lab 2 we will learn how to identify groups of Pods, control a backend update and run workloads in separate development and production environments.

### Prepare for Lab 2

Keep VS Code, your terminal and Kubernetes running.

1. Click the **X** on any remaining YAML editor tabs to close them. Do not delete the files.
2. If Explorer is hidden, click the **Explorer (files) icon** to restore it.
3. Close this Lab 1 preview by clicking the **X** on its tab.
4. Expand `labs02` in Explorer, right-click `lab2.md` and select **Open Preview**.
5. Wait for your instructor before beginning Lab 2.

---

© QA Michael Coulling-Green
