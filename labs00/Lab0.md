# Lab 0 – Getting started with your Kubernetes training environment

**QAKF – Kubernetes Fundamentals | KIND edition**

Allow approximately 10–15 minutes. Your instructor will guide you through this first lab.

## Introduction

Welcome to Kubernetes Fundamentals. If you are reading these formatted instructions in Visual Studio Code (VS Code), you are in the right place!

Your instructor has guided you to this lab preview. Your training environment has already been prepared for you. You do not need to install or start anything.

You do not need previous experience of Kubernetes or the command line. We will introduce the tools and commands one step at a time. By the end of this lab, you will be comfortable using the workspace and ready to begin the Kubernetes exercises in Lab 1.

## Task 1 – Getting familiar with your workspace

Take a moment to look at the VS Code window in front of you. Throughout the course, you will use three main areas:

| Area | Where to find it | What you will use it for |
|---|---|---|
| Explorer | On the left | Finding course folders and files |
| Editor | Main area, where you are reading this lab | Reading instructions and editing files |
| Terminal | Along the bottom, when open | Entering commands and viewing results |

In Explorer, notice the other lab folders, such as `labs01` and `labs02`. You will work through these later in the course. For now, leave this preview open.

The instructions are stored in Markdown (`.md`) files. The preview displays these as formatted text, rather than showing the underlying source. You do not need to edit the instructions.

Keep this preview visible so that you can refer to the instructions while using the terminal.

### Enable Auto Save

During the course, you will create and edit files in VS Code. Auto Save automatically saves your changes, so you do not need to save each file manually.

1. Click **File** in the menu at the top of VS Code.
2. Look for **Auto Save**. If there is no tick beside it, click **Auto Save** to enable it. If it is already ticked, leave it enabled.
3. Open the **File** menu again to confirm that **Auto Save** is ticked, then click back inside the lab preview.

Leave Auto Save enabled throughout the course. When you edit a file, allow a moment for your changes to be saved before running the next command.

## Task 2 – Using the PowerShell terminal

A terminal is an area where you type instructions for the computer instead of selecting buttons. PowerShell is the command-line environment we will use on Windows.

1. If the terminal is not already visible, choose **Terminal > New Terminal** from the VS Code menu.
2. Look at the bottom of the VS Code window. You should see a terminal with a prompt beginning with `PS`. The terminal profile should be PowerShell 7 (usually named PowerShell, rather than Windows PowerShell). If you are unsure, ask your instructor.

### Running a command

Throughout the course, commands are displayed in boxes like the one below.

1. Move your mouse over the command box and click the **Copy** button in its top-right corner.
2. Click inside the terminal and right-click to paste the command.
3. If the command has not already executed, press **Enter**.

```powershell
Get-Location
```

Use this same method whenever the lab asks you to run a command.

This asks PowerShell which folder you are currently working in. Your response should resemble:

```text
Path
----
C:\qakf-kind
```

The prompt may look like this:

```text
PS C:\qakf-kind>
```

The prompt is displayed by PowerShell. You do not type or copy the `PS C:\qakf-kind>` part. Enter only the command itself.

If your current folder is different, run the following command to move into the course folder:

```powershell
Set-Location C:\qakf-kind
```

Run `Get-Location` again to confirm the location. Unless a lab tells you otherwise, run course commands from this folder.

A few useful habits: run one command at a time, wait for the prompt to return before entering the next command, and use the Up Arrow key to recall a previous command. Some commands print nothing when they succeed. You can scroll up in the terminal to revisit earlier output.

**Checkpoint:** You have entered a command, read its response and confirmed your working folder. If you receive an error, check the copied text and ask your instructor if you cannot resolve it. Do not install or reconfigure software yourself.

## Task 3 – Enable command completion

Throughout the course, you will use a command-line tool called `kubectl` to communicate with Kubernetes. Tab completion helps you enter commands and resource names without having to type them in full.

We will configure PowerShell to enable this feature automatically whenever you open a new terminal. You do not need to understand the following two setup commands; we will introduce Kubernetes commands in Lab 1.

Run the following command:

```powershell
if (-not (Test-Path $PROFILE)) { New-Item -ItemType File -Path $PROFILE -Force }
```

This creates your PowerShell profile (a file containing personal terminal startup settings) if it does not already exist.

Run the following command:

```powershell
if (-not (Select-String -Path $PROFILE -SimpleMatch 'kubectl completion powershell | Out-String | Invoke-Expression' -Quiet)) { Add-Content -Path $PROFILE -Value 'kubectl completion powershell | Out-String | Invoke-Expression' }
```

This adds the command completion setting to your profile if it is not already present. It is normal for this command to display no output.

To activate the setting
1. Click the dustbin icon in the terminal pane to close your current terminal.
2. From the menu at the top of VS Code, select Terminal → New Terminal.
3. A new PowerShell terminal will open with Tab completion automatically enabled.

Your new terminal should open without errors. If you see an error, ask your instructor for help before continuing.

We will demonstrate how to use Tab completion in Lab 1.

## Task 4 – Check that your workspace is ready

Before moving on, check that:

- [ ] You can find the lab folders in Explorer and read the formatted instructions in Preview.
- [ ] Auto Save is enabled in the File menu.
- [ ] You can copy a command, paste it into the PowerShell terminal and read the result.
- [ ] Your working folder is `C:\qakf-kind`.
- [ ] You have configured command completion and opened a new PowerShell terminal without errors.

If anything is not as expected, ask your instructor for help before continuing. You do not need to install software or configure the training infrastructure.

## Open Lab 1 Instructions

Leave VS Code and your PowerShell terminal open.

1. In Explorer on the left of VS Code, click the `labs01` folder to expand it. If Explorer is hidden, click the Explorer (files) icon on the far left to restore it.

The next command will close this document and open a new one in its place. Leave this new document open and wait for your instructor to tell you when to begin.

2. Right-click `lab1.md` and select **Open Preview**.


---

© QA Michael Coulling-Green
