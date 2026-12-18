---
name: steam-deploy
description: "Builds the Windows export and uploads it to Steam (App ID 4948960) with steamcmd from the Steamworks SDK. Use when asked to make a Windows or Steam build, or to upload, deploy, push or publish the game to Steam."
argument-hint: "[--build-only] [--no-build] [--preview] [--branch <name>]"
user-invocable: true
allowed-tools: Read, Bash, AskUserQuestion
---

# Steam Deploy

Exports the `Windows Steam` preset to `build/steam` and uploads it to Steam,
live on the `sleeper-agent-multiplayer` beta branch.

**App 4948960 is named "Karda" on Steam and already had a build of that game live
on its default branch (seen 2026-12-13).** This skill never touches the default
branch. steamcmd cannot set it live either; only the person can, on the
Steamworks site.

## Constants

| Name | Value |
|---|---|
| Script | `.claude/skills/steam-deploy/steam-deploy.sh` (below: `$S`) |
| App ID | read from `assets/data/net/steam.tres`; the depot is App ID + 1 |
| Output | `build/steam`: `SleeperAgent.exe`, `SleeperAgent.pck`, two DLLs (gitignored) |
| SDK | `E:/steamworks_sdk_165` |
| Login name | one line in `E:/steamworks_sdk_165/build_user.txt`, outside the repo |
| Upload branch | `sleeper-agent-multiplayer` (chosen by Abdul 2026-12-13) |

## Arguments

- `--build-only` — steps 1 and 2, no upload.
- `--no-build` — upload the existing `build/steam`.
- `--preview` — Steam checks the build and uploads nothing.
- `--branch <name>` — another beta branch instead of `sleeper-agent-multiplayer`.

## Steps

### 1. Check

```bash
bash .claude/skills/steam-deploy/steam-deploy.sh check
```

For an upload, fix these first. With `--build-only` they do not matter.

- **`login name MISSING`**: ask for the Steam **login name** (not the display
  name) of the account that uploads builds, and write it to the file. It needs
  *Edit App Metadata* and *Publish App Changes To Steam* on this app.
- **`steam login NOT SAVED`**: the person runs this in their own terminal, types
  the password and the Steam Guard code there, and says when it is done. The
  first run also updates steamcmd. **Never ask for, type or store the password.**

```powershell
& "E:\steamworks_sdk_165\sdk\tools\ContentBuilder\builder\steamcmd.exe" +login <login name> +quit
```

### 2. Build (skip with `--no-build`)

```bash
bash .claude/skills/steam-deploy/steam-deploy.sh build
```

Takes about 15 seconds; allow 600000 ms. It adds the export preset if this
checkout has none, exports, checks the four files, and starts the exported game
headless twice: to the main menu, then a copy in `build/steam-check` straight into
a solo run. Any exit code but 0: stop, show the lines it printed, and do not
upload. If the game says `Steam not available`, report the reason; that does not
block the upload. `ConnectToGlobalUser failed` means nobody is signed in to the
Steam app on this PC.

### 3. Confirm

Ask, and wait for a clear yes. `--preview` needs no question.

> Upload `<label>` to Steam app 4948960 and put it live on the `<branch>` branch?
> Cheats are <on/off> in this build.

`<label>` and `cheats in release` come from step 1.

### 4. Upload

```bash
bash .claude/skills/steam-deploy/steam-deploy.sh upload --desc "<label>" --branch sleeper-agent-multiplayer
```

Run it in the background if the connection is slow; the build is about 120 MB.
The log is `build/steam-upload/steamcmd.log`, with more in
`build/steam-upload/output/`. Common failures:

| Log says | Cause |
|---|---|
| a login failure or a password prompt | the saved login expired: back to the login command in step 1 |
| `Failed to get application info` | wrong App ID, or this account has no access to the app |
| `status = 6` | no rights on the app or depot, or an empty `build/steam` |
| the branch could not be set live | the branch does not exist on the Steamworks site yet |

### 5. Report

- `Build: fresh export` or `Build: SKIPPED (--no-build), made <last build time>`.
- `Upload: BuildID <n>`, only when the log shows a BuildID and the script exited 0.
  Otherwise `Upload: NOT DONE — <reason>`. For a preview: `Upload: PREVIEW ONLY,
  nothing was sent`.
- `Branch: asked for <branch>, not confirmed`. The log never says whether the branch
  went live, and `info` hides private branches, so the person checks it on the
  builds page or under *Properties > Betas*. `info` does show the default
  (`public`) branch: say whether its `buildid` stayed the same.
- The builds page: https://partner.steamgames.com/apps/builds/4948960

**First upload only**: the person does these once on the Steamworks site, then
publishes the changes there. Uploading works without 2, but starting does not.

1. *SteamPipe > Builds*: check that a beta branch named `sleeper-agent-multiplayer`
   exists, or create it. Do this before the upload, or Steam has no branch to put
   it on.
2. *Installation > General Installation*: add a launch option for `SleeperAgent.exe`,
   limited to that branch, and keep the one for `exploration-project.exe`: the
   Karda build on the default branch starts with it. The `info` command of the
   script prints the options Steam has.
3. Testers pick the branch in Steam: the game's *Properties > Betas*.

**Renamed 2026-12-19**: the exe was `LastDose.exe` until then, and the branch's
launch option may still point at it. A build uploaded since then has only
`SleeperAgent.exe`, so the person changes that launch option to
`SleeperAgent.exe` on the Steamworks site and publishes, or the branch will not start.
