---
name: install-acp-agent
description: Install, upgrade or repair ACP agents such as Codex, "Claude Code", "Kimi" and OpenCode on this Android device. Use when the user gives an install command, asks for an unattended install, or reports an unfinished one, including Chinese requests such as "安装 Codex", "安装 OpenCode" or "安装未完成".
---

# Install an ACP agent on this device

The Omnibot agent that already works does the install. After loading this skill with skills_read, run everything through terminal_execute in the built-in Linux / PRoot environment of this device. Do not move the install to a developer computer, and do not ask the target agent, which is not installed yet, to install itself.

## 1. Confirm the target and the environment

A command supplied by the user is install material that still needs checking. Confirm the target agent, the official source and the wanted version. If no version is given, look up the currently supported official one; do not treat the version that was current when this skill was written as a permanent default.
Run inspect-runtime.sh from the scriptsDir of this skill through terminal_execute and read the actual output. The script only checks the system, architecture, package manager and runtimes; it downloads nothing and changes no configuration. Also check whether the target start command already exists, and keep any existing install, configuration and history.
Done when: you know the actual distribution and CPU, whether Node/npm are available, and which dependencies are missing. Do not treat Android PRoot as a separate Linux kernel.

## 2. Check the official install instructions

Read the current official README, release notes and ACP adapter documentation of the target project. Confirm the package name, maintainer, version, Node engines, CPU, musl/glibc and authentication method. A plain chat CLI does not necessarily support ACP; check the official ACP start method and do not guess an --acp flag.
Prefer the official installer or a package manager. If upstream does not support this environment, name the exact incompatibility and do not pretend it works.
Done when: you have a traceable official source and an install command that suits this device.

## 3. Install and diagnose step by step

Add missing runtimes first, then install the ACP adapter. Use apk or apt-get only after confirming the distribution; check existing versions and avoid installing twice. After each terminal_execute, wait for the real exitCode and stdout/stderr/errorMessage before deciding the next step, and do not run dependent steps concurrently.
When a download fails, check separately the DNS resolution of the target domain, HTTPS connectivity, device time, certificates and the current proxy settings. Do not print the full environment, keys or auth headers. A phone cannot use the 127.0.0.1 proxy address of a computer. Report connection reset, timeout, certificate error, missing package and wrong architecture as different problems; do not answer all of them with a reinstall.
Do not get an install through by turning off TLS verification, clearing app data, uninstalling the app or defaulting to full access. PRoot provides no separate kernel, and a successful install does not prove that isolation such as Landlock is available. Retry only after fixing a known cause, and keep the failed steps and redacted errors.
If the terminal tool itself cannot start, stop explicitly at the base environment stage and guide the user to repair it from the existing terminal environment settings; do not claim that install commands have run.
Done when: the package manager succeeded and the start file exists, or the blocked stage and its evidence are reported.

## 4. Save a plan the user can edit

Save a record of this install in the current user workspace: official source, installed version, distribution/architecture, install command, start command, arguments, working directory, names of required environment variables and verification results. Do not write keys into the record; credentials come from the existing model configuration of the user.
Save an editable install script only in a separate directory chosen by the user, so that it does not overwrite a managed installer or a built-in skill. Check the existing version and configuration before running it again. Do not edit private app registries on your own. If no current tool can register an ACP agent, give the verified start command, each argument and the environment variable names, and guide the user to save them in the existing custom entry under "Agent mode → +". State this manual step clearly and do not claim that the agent was registered automatically.

## 5. Verify, then report

Verify in order: the actual version, the official ACP initialize, a real conversation inside the app and one tool call without side effects. Reuse the existing Conversation → Session → Turn lifecycle of the app and do not build a second agent loop.
Quit and reopen the target agent, confirm that the start configuration and user files are kept, and repeat the same operation.
Report "dependencies installed", "ACP handshake passed", "app conversation/tools passed" and "restart passed" separately. List what was not run, failed or still needs verification on a real device; version output or a successful emulator run does not replace acceptance on a real device.
