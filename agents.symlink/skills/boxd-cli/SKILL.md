---
name: boxd-cli
description: |
  Manage boxd cloud machines from the user's local terminal using the **external** `boxd` CLI.
  Use when: creating, forking, listing, stopping/starting, or destroying machines; running commands inside
  machines; copying files to/from machines; managing HTTPS subdomain proxies; configuring
  auto-suspend; delegating work to in-VM agents. Also use when the user says "boxd", "spin up a
  machine", "deploy this", "run this in the cloud", "make this live", or mentions `*.boxd.sh` URLs.
  This skill is for the **external CLI** (runs on the user's laptop). For the **internal (in-VM)
  CLI** available inside every boxd machine, use the `boxd` skill instead.
---

# boxd CLI (external)

boxd gives you full Linux computers in the cloud that boot in ~2 seconds. Each machine gets a public IP, persistent disk, and automatic HTTPS at `https://name.boxd.sh`. You fork them like git branches, run many in parallel, destroy them when done.

You are on the user's **local machine** — this is the **external** `boxd` CLI. It talks to the boxd public gRPC API and manages machines remotely. The CLI binary is `boxd`, installed at `~/.local/bin/boxd`.

> There is also an **internal** `boxd` CLI pre-installed *inside* every machine, used for in-VM operations. Both share the `boxd` name, but they are separate binaries with overlapping-but-different command surfaces. This skill documents the external one.

> **Flags vs. behavior.** `boxd <cmd> --help` is the authoritative, always-current reference for *syntax* — flags and subcommands, straight from the installed binary, so it never drifts. This skill is the reference for *behavior* — semantics, scoping, security caveats, gotchas, and when to reach for each command. If the two ever seem to disagree on what a command *does*, trust the behavior described here.

## Command shape

The surface is a nested tree. Top-level groups:

- **`machine`** (alias `m`) — everything about machines: create, list, inspect, run, connect, copy, publish ports, custom domains, networks, checkpoints, backups, resize, share, state control, remove, rename, per-machine settings, coding agent sessions (`machine agent`).
- **`snapshots`** (alias `snap`) — save machine state and spin up fast copies.
- **`disks`** — standalone storage you attach to a machine, then move to another one later.
- **`teams`** — org-scoped sub-groups of members, each with an optional default snapshot.
- **`auth`** — identity, orgs (create, rename, roster, invites), sign-in, API keys.
- **`manage`** — billing (plan, balance, activity), usage and cost, integrations, the org's wildcard domain, the org's default machine size, and the org's default backup schedule.
- **`env`** — environment variables and secrets injected into your machines.
- **`config`** — CLI settings (api-url, client-utils).
- **`feedback`** — report a boxd call that should have worked.
- **`docs` / `completions` / `version`** (`--version` / `-V` print the same), and **`upgrade`** (alias `update`): prints the command that installs the latest CLI over this one.

`remove` is the canonical delete verb everywhere, with `rm` as the alias. Common aliases: `m` (machine), `snap` (snapshots), `ls` (list), `ssh` (connect), `info` (get), `rm` (remove). `connect`, `new`, `list`/`ls` and `agent` also exist at the top level (`boxd connect <vm>`, `boxd new`, `boxd ls`, `boxd agent ...`); `fork` lives under `machine` (`boxd machine fork <vm>`).

## Working with boxd: use what it already has

Before you build something yourself — a rollback script, a tunnel, a config file holding a credential, a reminder to clean up — check whether boxd already does it. It usually does, and its version is safer and survives the session: a boxd machine is a whole persistent computer with a URL, it can be copied with its memory, saved and restored, put to sleep, given secrets (bound to the hosts they are for, so it only holds a placeholder), and told when to delete itself. Users describe outcomes, not commands, so translate what they want into these features, and say which one you used and why.

A few examples of the rule:

- **Changing a machine you can't easily rebuild** (an upgrade, a migration, an experiment): take a checkpoint first (`machine checkpoint save`), or `machine fork` it and work on the copy, so the original stays as it was.
- **A credential a machine needs** (an API key, a database password, a token): `env set NAME --secret`, plus `--domains <host>` when you know where it is sent, so the machine only holds a placeholder. Not a file you write, and never the value typed on a command line. In an org, add `--scope private` for the user's own machines: there the default scope is `shared`, which only machines shared with the org receive.
- **A copy for someone else, or several attempts in parallel**: `machine fork` (memory and running processes included); for many copies of a prepared setup, `snapshots save` once and `machine new --from-snapshot` each time.
- **An app someone should open in a browser**: the machine's own HTTPS URL, with `machine proxy` pointing at the app's port, rather than a tunnel or a web server you set up.
- **Paying only while it's used**: `machine hibernate`, or the idle timeouts in `machine config`; `remove` deletes the disk and everything on it.
- **A machine that should not outlive a task**: `--delete-after` on `machine new` (or `machine config set <vm> delete-after`), rather than counting on someone to remember.

When nothing in boxd fits, build it yourself, but look first: `boxd <command> --help` and the sections below.

## Interactive mode vs. scripts

boxd behaves differently depending on whether it's attached to a terminal:

- **In a terminal**, missing required arguments open a **picker or prompt** instead of erroring (e.g. `boxd machine remove` lists your machines to choose from), and **destructive actions ask for y/N confirmation** instead of requiring `-y`. Running bare `boxd` in a terminal drops into an **interactive REPL** (`boxd (org)>`) where you type the same commands without the `boxd` prefix (`machine ls`, `connect`, …) with full tab-completion; per-line `--org`/`--token`/`--api-url` are rejected there (they're fixed for the session).
- **In a pipe / script / CI** (or with `--json`), there are **no prompts** — a missing required arg is a clean error and destructive commands require `-y/--confirm`. **Agents should always pass every argument explicitly and use `--json`.** Never rely on a prompt in automation.
- **`-y/--confirm` exists only where boxd destroys, overwrites or reboots something:** `machine remove`/`rename`/`resize`, `snapshots remove`, `disks remove`, `machine checkpoint remove`/`restore`, `machine backup remove`/`restore`, `teams destroy`, `auth org remove-member`, `machine domain add` and `manage domain set`. Everything else takes no `-y`, including removes that only ask in a terminal (`env remove`, `auth keys remove`, `machine stop`/`reboot`): in a script they just run, and an added `-y` is a usage error.
- **Check a flag before you use it.** Flags differ between commands that look alike, so when you aren't sure a command takes a flag, run `boxd <command> --help` first rather than guessing. On a usage error (`unexpected argument`), read that command's `--help` and retry; don't try variations.

## Install

```bash
curl -fsSL https://boxd.sh/downloads/install.sh | sh
```

On Windows, in PowerShell (not cmd):

```powershell
irm https://boxd.sh/downloads/install.ps1 | iex
```

Installs to `~/.local/bin/boxd` (`~\.local\bin\boxd.exe` on Windows). Supports macOS (arm64), Linux (x86_64, arm64) and Windows (x86_64). No sudo or administrator needed. For a non-interactive install with everything, pass `--yes` (`curl … | sh -s -- --yes`), or on Windows `& ([scriptblock]::Create((irm https://boxd.sh/downloads/install.ps1))) -Yes`.

## Auth

```bash
boxd auth login                        # Browser-based device auth (one-time)
boxd auth logout                       # Remove stored credentials
boxd auth                              # Show your identity + the orgs you belong to
```

Credentials are cached locally after `login`. Any command that needs auth will auto-start the login flow if no credentials are found. For non-interactive use (CI, scripts), pass a token:

```bash
boxd --token=TOKEN <command>           # Explicit flag (hidden global)
BOXD_TOKEN=TOKEN boxd <command>        # Env var (same effect)
```

## API keys

Long-lived API keys for CI, scripts, and agent integrations. Created on-demand; the raw value is shown only once at creation time.

```bash
boxd auth keys create NAME                            # mint a new key, raw value to stdout
boxd auth keys create NAME --expires-in-secs=86400    # with expiry
boxd auth keys create NAME --org myorg                # fence the key to a specific org
boxd auth keys create NAME --kind org                 # userless service credential (org admin only)
boxd auth keys list                                   # id, name, prefix, org, kind, created by, last used, expires (alias: ls)
boxd auth keys remove NAME_OR_ID                      # revoke by key name or id (alias: rm)
```

Every key is fenced to ONE org — it never grants account-wide access. Without `--org`, the key is fenced to your active org context. `--kind member` (the default) acts as you within that org; `--kind org` is a userless service credential limited to the org's SHARED machines (requires org admin). An org key keeps working after the person who made it leaves the org, so every admin of the org sees the org's `--kind org` keys in `keys list` and can `keys remove` them; a member key stays visible to its maker only.

`keys create` writes the raw `bxd_...` value to stdout; the warning + id + expiry go to stderr. To put it straight into a GitHub secret:

```bash
KEY=$(boxd auth keys create "gh-actions deploy owner/repo")
gh secret set BOXD_API_KEY --repo owner/repo --body "$KEY"
```

### Key JSON schemas

- `auth keys create --json` → `{"id": str, "api_key": str, "expires_at": int}` (`expires_at: 0` = no expiry)
- `auth keys list --json` → `[{"id", "name", "prefix", "org", "kind", "created_by", "last_used", "expires"}, ...]` (`created_by` is `"you"` for your own keys)

## Machine tokens

A short-lived token that acts on a few machines only: for code you don't fully trust (eval workers, agents) that should run commands and move files on its assigned machine and nothing else.

```bash
boxd machine token MACHINE [MACHINE...]               # token to stdout, valid 1 hour
boxd machine token MACHINE --expires-in 2h            # 3600, 90m, 2h, ... at most 24h
BOXD_TOKEN=$(boxd machine token eval-1) python run_eval.py
```

With the token, the CLI or the SDKs (`token=` / `BOXD_TOKEN`) can run commands, copy files, start, stop and resize those machines and change their settings. They can't delete them, create or fork machines, change networks, egress or secrets, see other machines, or manage the account. The machines must be in one org. The token is pinned to the machines' ids, so renaming a machine keeps it working. A token minted with an API key never outlives that key, and removing the key ends every token minted with it. A command or file transfer still running when the token expires is ended.

The API enforces this. A command the token runs inside a machine has what any process in that machine has: on a machine that is not isolated, that includes the machine's own boxd access, which reaches the rest of the org. For code you don't trust, use isolated machines (`boxd machine new --isolated`).

- `machine token --json` → `{"token": str, "id": str, "expires_at": int, "machine_ids": [str]}`

## Global flags

- `--json` — machine-readable JSON output instead of text (only visible global flag besides `--help`)
- `--api-url=URL` / `BOXD_API_URL` — override API server (hidden; persist with `boxd config set api-url`). Each API server keeps its own login and org selection: run `boxd auth login` once per server; signing in to one doesn't sign you out of another
- `--token=X` / `BOXD_TOKEN` — auth token, overrides stored credentials (hidden global)
- `--org=NAME` — run in a specific org context (hidden global; persist with `boxd auth switch`)
- `--region=ID` / `BOXD_REGION` — the region for machine, snapshot and disk commands and the org's wildcard domain (`manage domain`); `--region all` lists every region, and only lists take it (see Regions)

## Machine lifecycle

```bash
boxd machine new                                    # Create machine, auto-named (~2s boot)
boxd machine new myvm                               # Create with a specific name
boxd machine new --vcpu 1 --memory 4G               # Pick a size: 1 vCPU/4G, 2/8G, 4/16G, or 8/32G (the only supported sizes, up to your org quota; omit for the default; naming one dimension picks its size). Fresh machines only - forks/snapshots keep their source's size
boxd machine new --auto-suspend-timeout=60          # Idle secs before standby (0 = disabled)
boxd machine resize myvm --vcpu 2 --memory 8G -y    # Change to another size (1 vCPU/4G, 2/8G, 4/16G, or 8/32G, up to your org quota). Running: requires -y and reboots to apply (open exec/SSH sessions drop); stopped: applies at next start, no -y needed. Resume/wake standby or hibernated machines first. Confirm with `machine get` (size / vcpu / memory_bytes)
boxd machine new --auto-hibernate-timeout=600       # Idle secs before cold hibernate (0 = disabled)
boxd machine new --auto-destroy-timeout=86400       # Secs after (re)start before the machine is destroyed, irreversibly (0 or omitted = disabled)
boxd machine new --delete-after=2h                  # Delete the machine 2h from now (wall-clock; fires even while it sleeps), or at a cron time: --delete-after="0 18 * * *" (UTC). Irreversible. See "Delete-after" below
boxd machine fork myvm                              # Fork a machine (live: disk + RAM + running processes). Default name: myvm-fork
boxd machine fork myvm --auto-suspend-timeout=60    # Fork also takes the timeout flags
boxd machine new --networks=net-a,net-b             # Networks the machine joins (also on fork; omit = the org default network)
boxd machine new --isolated                         # Sandbox: reachable only via a shared network (also on fork, one-way - can only ADD isolation)
boxd machine new --no-ssh                           # SSH off: nothing answers SSH for it (`machine connect`/`exec` still work). Also on fork and --from-snapshot, which otherwise keep the source's setting; --ssh turns it on there. See "SSH on or off" below
boxd machine new --os windows --no-rdp              # A Windows machine with RDP off (omit for your org's default, `manage defaults`). Also on fork and --from-snapshot, which otherwise keep the source's setting; --rdp turns it on there. See "RDP (Windows machines)" below
boxd machine networks myvm net-a,net-b              # Change a machine's networks later (--clear reverts to the org default)
boxd machine fork myvm myvm-exp                     # Fork with a specific name (also: machine new --fork myvm)
boxd machine fork shared-vm --shared                # Keep a fork of a shared machine shared (default: private)
boxd machine fork myvm --delete-after=0             # A fork gets a fresh copy of the source's delete-after timer; 0 = none, or pass another duration/cron
boxd machine new --from-snapshot my-workspace       # Create from a snapshot (restores memory+disk, fast)
boxd machine new --from-snapshot my-workspace@4     # Create from an older version the snapshot keeps (`snapshots versions my-workspace`)
boxd machine new --team eng                         # Borrow a team's default snapshot as the starting image (name or id). If --from-snapshot is also given, that wins. Doesn't associate the machine with the team.
boxd machine list                                   # List all machines (alias: ls)
boxd machine get myvm                               # Machine details (alias: info)
boxd machine remove myvm --confirm                  # Destroy. Requires --confirm (or -y). Cannot be undone. (alias: rm)
boxd machine rename myvm myvm2 --confirm             # Rename. Requires --confirm (-y): reboots (cold) unless stopped so the new hostname applies. URL/SSH follow immediately.
boxd machine new --label env=prod --label gpu=a100  # Label the machine (repeatable; also on --fork, --from-snapshot and machine fork). See "Labels" below
boxd machine list --label env=prod                  # Only machines with these labels (key=value or bare key; repeatable, ANDed)
boxd machine list --owner octocat                   # Only one person's machines (user id or GitHub username; others' private machines never show)
boxd machine remove --label run=nightly -y          # Destroy every matching machine not shared with the org (lists them first). See "Labels" below
```

`boxd m ...` is the short alias for `boxd machine ...`. All commands accept `--json`.

Every create path (`new`, `--fork`, `--from-snapshot`) prints the boot/start time and a source (`standalone`, `fork/<origin>`, or `snapshot/<name>`). A boot of `starting` means the machine wasn't ready yet when the command returned (common when creating several at once); poll `machine get NAME --json` for `status: running`.

A fork inherits its source's automations **paused**, so a schedule or webhook is not handled twice. So does a machine created from a snapshot (`--from-snapshot`, or a plain `new --team` that uses the team's default snapshot): the snapshot captures the source's automations when it's saved, and every machine created from it starts them paused. `machine fork`, `machine new` and `snapshots save` say how many; inside the new machine, `run jobs` lists them and `run restart <ID>` starts one there.

### Labels

Labels are `key=value` metadata for grouping and finding machines: tag what a machine is for, then list or clean up by tag.

```bash
boxd machine label list myvm                        # Show a machine's labels
boxd machine label set myvm env prod                # Add a label or change its value ("" for an empty value)
boxd machine label remove myvm owner team           # Remove labels by key (a missing key is fine)
boxd machine label clear myvm                       # Remove every label
boxd machine list --label env=prod --label gpu      # key=value matches the value, a bare key matches any value; every term must match
boxd machine remove --label run=nightly             # Lists the matches + count, then asks (terminal only)
boxd machine remove --label run=nightly -y          # Required in scripts / with --json
boxd machine remove --label env=dev --include-shared -y  # Also remove matching machines shared with the org (they may be teammates')
```

- **Rules.** Keys are 1–63 characters of lowercase `a-z`, `0-9`, `.`, `_`, `/`, `-`, starting and ending with a letter or digit (uppercase is refused, not lowercased). Keys starting with `boxd/` are reserved for the platform. Values are up to 256 characters with no control characters or invisible formatting characters (bidi controls, zero-width characters), and may be empty (`key=`). At most 64 labels per machine.
- **Forks and restores inherit labels.** `machine fork`, `machine new --fork` and `machine new --from-snapshot` copy the source's labels (a snapshot keeps the labels its source had when saved); `--label` flags are merged over them key by key.
- **Bulk remove** never runs on an empty selector. Machines shared with the org match too, but they may be teammates', so they are listed and skipped unless you pass `--include-shared`. It keeps going past a machine that fails to remove and exits non-zero if any did. `--json` → `{"matched": [...], "skipped": [...], "removed": [...], "failed": [{"name","error"}, ...]}` (`skipped` = shared matches left alone).
- **Where they show.** `machine get` has a `labels` row. `machine list` adds a LABELS column (the first two, then `+N`) once any machine has labels. In `--json`, `labels` is an object (`{"env":"prod"}`) on `machine list`, `machine get`, and every `machine label` command (`{"name","labels"}`, the labels after the change).

### State control

Three categories of state transition, all `boxd machine <verb> <machine>`:

```bash
boxd machine start myvm       # start a stopped machine
boxd machine stop myvm        # stop (disk persists; running processes are lost)

boxd machine reboot myvm      # cold reboot (disk persists; running processes are lost)

boxd machine pause myvm       # standby (warm; sub-millisecond resume, preserves memory)
boxd machine resume myvm      # resume a paused machine

boxd machine hibernate myvm   # cold snapshot to disk now (frees host RAM)
boxd machine wake myvm        # wake a hibernated machine
```

- **start / stop / reboot** — lifecycle. Cold: kills the VMM process. Disk persists; running processes and in-memory state are lost. ~2s to come back.
- **pause / resume** — warm standby. Freezes the VMM, keeps memory + running processes + open sockets. Resume is sub-millisecond. Status becomes `standby`. Same mechanism as auto-suspend, user-triggered.
- **hibernate / wake** — cold snapshot to disk, freeing host RAM. A hibernated machine wakes only on a new connection through boxd (HTTPS or SSH, including over the org's tailnet, or `boxd machine exec`), not on a raw exposed port and not on its own cron jobs.

Use `pause` for cost savings without losing state. For a cold kernel/config restart, `stop` then `start`.

### JSON response schemas

- `machine new --json` → `{"name","id","url","source","boot","paused_automations"}` (`paused_automations`: how many automations a machine from a snapshot started with paused, `0` otherwise; see above)
- `machine fork --json` → the same, with `"paused_automations"` counting the source's automations the fork inherited paused
- `machine list --json` → `[{"name","status","size","url","source","sharing","ttl","vcpu","memory_bytes","delete_at_ms"}, ...]` (`size` is the compact label, e.g. `2x8G`; use `vcpu`/`memory_bytes`. `ttl` is the delete-after time left, `-` for none; `delete_at_ms` its deadline in unix ms, `0` for none)
- `machine get --json` → `{"name","id","status","size","url","ssh","ssh_disabled","source","public_ip","auto_suspend","auto_hibernate","delete_after","sharing","domains","networks","isolated","egress","vcpu","memory_bytes"}` (`size` is the label, `vcpu`/`memory_bytes` the numbers; `delete_after` is e.g. `in 1h 59m (…)` or `off`; `ssh` is the ssh command, or `off` when `ssh_disabled` is true; `rdp` is `null` except on a Windows machine: `{"host","port","user","enabled","password_set"}`)
- `machine rdp <vm> --json` → `{"name","host","port","user","enabled","password_set","rdp_file"}` (`rdp_file`: the file `--rdp-file` wrote, else `null`); `machine rdp reset-password <vm> --json` → `{"password","user"}`
- `machine start|stop|hibernate|wake --json` → `{"name","status"}`
- `machine pause --json` → `{"name","status":"standby","suspend_us": int}`
- `machine resume --json` → `{"name","status":"running","resume_us": int}`
- `machine remove --json` → `{"name","status":"destroyed"}`
- `machine resize --json` → `{"name","vcpu","memory_bytes","rebooted"}`
- `manage size --json` → `{"vcpu","memory_bytes","ceiling_vcpu","ceiling_memory_bytes"}`
- `manage backups --json` → `{"enabled","period_secs","retention_secs"}`
- `manage snapshots --json` → `{"set","keep","platform_keep","max_keep"}` (`set` false = the org has no setting of its own and `keep` is the platform's count); `manage snapshots set|clear --json` → the same plus `"versions_deleted"`
- `manage machine-limit --json` → `{"org_id","org_name","max_vms","vm_count","is_owner","requested_at","requested_max_vms","regions"}` (`requested_at` 0 = no request open; `regions` with several regions: `[{"region","vm_count"}]`, each region's count, since the limit applies in each region; `vm_count` is home's); `manage machine-limit request --json` → `{"requested_at","requested_max_vms"}`
- `manage defaults --json` → `{"idle.ignore-outbound": true|false|null, "bot-protection": "on"|"sleep_only"|"off"|null, "rdp": true|false|null, "proxy-auth": true|false}` (`null` = the org has no default for that key; `proxy-auth` is always on or off, and `set`/`clear` answer `{"key","value"}`: it reaches every inheriting proxy at once, so there is nothing to apply and no `--new-only`); `manage defaults get <key> --json` → `{"key","value"}`; `manage defaults set <key> <value> --json` → `{"key","value","applied_existing","machines_changed","snapshots_changed","machines_skipped"}`, and for `bot-protection` also `"machines_off"`
- `manage usage --json` → `{"org_id","org","period_start","period_end","currency","rates":{"vcpu_hour_micro","ram_gib_hour_micro","disk_gib_hour_micro"},"total_cost_micro","complete","vms":[{"vm_id","name","owner","owner_name","sharing","status","vcpu","memory_bytes","disk_bytes","running_seconds","standby_seconds","hibernated_seconds","stopped_seconds","vcpu_hours","ram_gib_hours","disk_gib_hours","cost_micro","complete"}, ...]}` (money in micro-units of `currency`, times in unix seconds; `*_hours` are in the rates' units, so cost is roughly hours x rate)
- `machine usage <vm> --json` → one `vms` entry from `manage usage`, plus `"period_start","period_end","currency","rates"`
- `manage billing activity --json` → `{"currency","balance_micro","comped","charged_through","entries":[{"entry_id","kind","amount_micro","created_at","charges"}, ...],"more"}` (`amount_micro` is signed: charges negative; daily `usage_charge` entries by default, `--granularity 15m` for 15-minute entries)

`status` values: `running`, `stopped`, `standby`, `hibernated`, `destroying`, `destroyed`, `failed` (plus transitional `starting`/`hibernating`/`rebooting` from the state verbs). `list` and `get` normalize the raw `suspended` state to `standby`. `source` is `standalone`, `fork/<name>`, or `snapshot/<name>:<version>`. `sharing` is `shared` or `private`.

## Snapshots

A snapshot captures a running machine's memory + disk at a moment in time, replicated across a few workers. Create a machine from it near-instantly with `machine new --from-snapshot`.

```bash
boxd snapshots save myvm my-workspace               # Save memory+disk as a named snapshot (machine keeps running)
boxd snapshots list                                 # name, version, status, storage, size, used (alias: ls)
boxd snapshots list --storage archived              # Only those whose storage is this: local, archiving, archived, unarchiving
boxd snapshots remove my-workspace -y               # Delete a snapshot and its replicas (alias: rm)
boxd snapshots unarchive my-workspace               # Restore an archived snapshot from object storage (returns at once)
boxd snapshots versions my-workspace                # The versions the snapshot keeps, newest first: version, current, status, storage, size, saved
boxd snapshots save myvm my-workspace --staged      # Save a version without making it current: machines keep starting from the current one
boxd snapshots promote my-workspace@5               # Make a version current: a staged one, or an older one to go back to (alias: rollback)
boxd snap save myvm my-workspace                    # `snap` is the short alias
```

Re-saving an existing name captures a new version (latest wins). How many older versions are kept is the org's setting (`manage snapshots`; the current one alone unless it is raised). `snapshots versions <name>` lists the ones kept, and `machine new --from-snapshot <name>@<version>` creates from one of them that is `ready` and `local`; a version that is no longer kept is "not found". The current version is the one `--from-snapshot <name>` uses. `snapshots save ... --staged` saves a version beside it without changing it (the snapshot must already have a version; the list shows it as `staged`), so it can be tried with `--from-snapshot <name>@<version>` first, and `snapshots promote <name>@<version>` makes any `ready`, `local` version current: a staged one, or an older one to go back to. After going back, the newer versions stay as staged ones and can be promoted again. A snapshot keeps as many staged versions as the org keeps versions: one more replaces the oldest staged one. `snapshots save` names the version it captures; `snapshots list` shows the version machines are created from, so the new one appears there once its capture is ready (`-` until a first save is, `v0` in `--json`). `used` counts the machines created from the snapshot.

`storage` is `local` for a snapshot on disk. Your boxd operator can move a snapshot to object storage to free disk: it then shows as `archiving`, `archived` or `unarchiving`, and machines can't be created from it until it shows as `local` again. `snapshots unarchive <name>` brings an archived one back. It returns at once: `storage` is `unarchiving` while the restore runs and `local` when it is done; if it goes back to `archived` the restore failed, and running the command again retries it. `machine new --from-snapshot` on an archived snapshot starts the same restore and fails with a message that says so: run it again once the snapshot is `local`. On a snapshot that is `archiving`, `snapshots unarchive` cancels the upload and the snapshot stays `local`. `snapshots save` over an archived snapshot's name needs no restore: the new version is saved to local disk and the snapshot is `local` again.

Snapshots are fenced to the org context that created them — they never cross an org boundary. `snapshots list` shows the active context's snapshots; switch with `boxd auth switch` to see another org's.

- `snapshots list --json` → `[{"name","version","status","storage","archived","size","used"}, ...]`
- `snapshots versions <name> --json` → `[{"version","current","status","staged","storage","size","created_at"}, ...]` (`version` as `v4`; `current` true for the one a create without a version uses; `status` `ready` or `saving`; `staged` true for a ready version above the current one; `created_at` epoch milliseconds)
- `snapshots promote <name>@<version> --json` → `{"snapshot_id","name","version","previous_version","changed"}` (`changed` false when it was the current version already)
- `snapshots unarchive <name> --json` → the snapshot's list row plus `"message"`: `{"name","version","status","storage","archived","size","used","message"}` (`storage` is `unarchiving` when a restore runs, `local` when there was nothing to restore)

## Checkpoints

A checkpoint captures a running machine's memory + disk at a moment in time, held on the machine's own worker and restorable **in place** (the machine reboots into that exact state, same name/URL/ports). Unlike snapshots they are per-machine, not replicated, and never become a reusable image — they live and die with the machine. Use them as quick "save points" before a risky change.

```bash
boxd machine checkpoint save myvm before-migration   # Capture memory+disk (machine keeps running)
boxd machine checkpoint ls myvm                       # name, status, size, created, available (alias for list)
boxd machine checkpoint restore myvm before-migration # Reboot the machine into the checkpoint (-y to skip confirm)
boxd machine checkpoint remove myvm before-migration  # Delete a checkpoint (-y to skip confirm; alias: rm)
```

## Disks

A disk is standalone storage: created independently of any machine, attached to one machine at a time, and outlives whatever it's attached to (unlike a machine's own boot disk). Move it to a different machine later without losing what's on it.

```bash
boxd disks new mydisk --size 10G                    # Create a disk (alias: create); attach it once `disks list` shows it ready
boxd disks list                                     # id, name, size, status, attached to (alias: ls)
boxd disks attach mydisk myvm --mount-path /mnt/data  # Attach to a machine (--read-only for ro); it shows at the machine's next start (`machine reboot myvm` if it runs)
boxd disks detach mydisk myvm                       # Detach (contents are kept); the machine must be stopped first (`machine stop myvm`)
boxd disks remove mydisk -y                         # Delete — must be detached from every machine first (alias: rm)
```

- `disks list --json` → `[{"id","name","size","status","attached_to"}, ...]`

Up to 10 checkpoints per machine. `available: no` means the checkpoint's worker is no longer the machine's worker (e.g. after a migration) — it can't be restored until they line up again.

- `machine checkpoint ls <vm> --json` → `[{"name","status","size","created","available"}, ...]`

## Backups (disaster recovery)

Off by default for the *schedule*, but you can always back up on demand. A backup uploads a machine's disk to object storage; restoring is a **full, destructive disk rewrite** (the machine cold-boots into the restored disk; unlike checkpoints, memory/running state is not restored).

```bash
boxd machine backup now myvm                              # Back up the disk right now, no schedule needed
boxd machine config set myvm backups.period 24h          # Enable a schedule: back up every 24h (also accepts e.g. 12h, 7d)
boxd machine config set myvm backups.retention 30d        # Keep backups for 30 days (default 7d if unset)
boxd machine config set myvm backups.period off           # Disable the schedule
boxd machine backup ls myvm                               # id, status, size, dedup, created, expires
boxd machine backup remove myvm <backup-id>               # Delete one backup (-y to skip confirm; alias: rm)
boxd machine backup restore myvm <backup-id>              # Overwrite the machine's disk with a backup (-y to skip confirm)
```

An on-demand backup uses the schedule's retention if there is one, else the org default, else 7 days.

A backup with no disk changes since the last one records a cheap "dedup" pointer instead of re-uploading; its `dedup` column names the backup it points at. You can't delete a backup another one still points at: delete the newer one first.

- `machine backup ls <vm> --json` → `[{"id","status","size","dedup","created","expires"}, ...]` (humanized strings; `dedup` names the backup a pointer-backup points at, else empty)

## Running commands in a machine

```bash
boxd machine exec myvm -- ls /app                   # Run a command. -- separates machine from cmd
boxd machine exec myvm -- 'cd /app && npm start'    # Shell constructs (pipes, &&, redirects) work
boxd machine exec myvm -e API_KEY=xxx -- env        # Set env vars (repeatable: -e K1=V1 -e K2=V2)
boxd machine exec myvm --timeout 30 -- long-thing   # Kill after N seconds
boxd machine exec myvm --tty -- htop                # Allocate a pseudo-TTY (for interactive tools)
boxd machine exec myvm --json -- CMD                # Capture as {"output": "...", "exit_code": N}
```

The `--` separator is required. Wrap commands containing spaces or shell metacharacters in single quotes.

**Exit codes are forwarded.** If the remote command exits 42, `boxd machine exec` exits 42, with `--json` too (after printing the JSON). Safe to use in pipelines and scripts.

**Stdin IS forwarded** by `machine exec` whenever stdin is not a TTY, so pipes and
redirects work: `cat file | boxd machine exec NAME -- 'tee /path'`. EOF propagates,
which is what lets `claude -p`, `jq` and `tar -xf -` terminate instead of hanging.
`boxd machine cp - NAME:/path` remains the byte-exact upload primitive and is still
preferable for file transfer:

```bash
# Upload a file from stdin
printf 'hello\n' | boxd machine cp - myvm:/home/boxd/greeting
cat data.json | boxd machine cp - myvm:/home/boxd/data.json

# For root-owned destinations, upload to /tmp/ then sudo mv
cat /etc/something | boxd machine cp - myvm:/tmp/something
boxd machine exec myvm -- 'sudo mv /tmp/something /etc/something'
```

### Streaming output for long-running commands

`boxd machine exec` streams stdout live. The trap: when an agent invokes it via
the **foreground Bash tool**, output is buffered and hidden until the
command exits — so a 5-minute install shows nothing for 5 minutes, then
dumps everything at once. The terminal looks frozen.

**Rule**: any `machine exec` step that might take >10s should be invoked
with `run_in_background: true` on the Bash call, then poll its output
file with `Read` (or `Monitor`) to surface progress as the command runs.
Never block the foreground on a long exec.

**Don't pipe through `tail`/`grep`/`head` at the top level.** Streaming
relies on stdout flowing live; `cmd | tail -200` buffers everything
until the command exits. If you want a copy of the log, use `tee`:

```bash
# good: streams live AND saves a log
time npm install 2>&1 | tee /tmp/npm.log

# bad: silent until exit
time npm install 2>&1 | tail -200
```

For multi-step work (installs, builds, deploys), **don't bundle it all
into one exec**. Split into discrete steps so the user sees progress, failures
point at the failing step, and you can retry just that step.

### Passing env vars to commands

```bash
boxd machine exec NAME -e KEY=VALUE -- 'echo "$KEY"'          # single var
boxd machine exec NAME -e A=foo -e B=bar -- 'echo "$A $B"'     # repeatable
boxd machine exec NAME -e PHRASE="hello world" -- '...'       # values with spaces are fine
```

The CLI wraps the command in `env KEY=VAL sh -c '<cmd>'` so `$KEY`
expansion happens in a child shell that inherits the env. Values with shell
metacharacters are shell-quoted and end up as literal text in `$KEY`, never
executed.

### Cloning private GitHub repos

Use the `oauth2:$TOKEN@…` URL form. It works for every token type GitHub issues today, including `gho_` (what `gh auth token` returns):

```bash
git clone "https://oauth2:${GITHUB_TOKEN}@github.com/<owner>/<repo>.git"
```

Don't use the Bearer-header form — it **silently rejects `gho_` tokens**. Don't use `https://x-access-token:$TOKEN@…` either — that fails for `gho_` and `ghp_`.

## File transfer

```bash
boxd machine cp ./local.txt myvm:file               # Upload to /home/boxd/file
boxd machine cp ./config.yaml myvm:/tmp/config.yaml     # Absolute path (the user `boxd` must be able to write there; for /etc and other root-owned places see below)
boxd machine cp myvm:file ./local.txt               # Download from /home/boxd/file
boxd machine cp myvm:/var/log/app.log -             # Download to stdout (pipe-friendly)
echo "hello" | boxd machine cp - myvm:greeting      # Upload from stdin
boxd machine cp -r ./dir myvm:apps                  # Recursive: lands as /home/boxd/apps/dir/... (the directory goes INTO the destination)
boxd machine cp --mode 700 ./deploy.sh myvm:deploy.sh  # Set the uploaded file's mode explicitly
```

An upload keeps the local file's mode, so an executable script stays executable
on the machine (recursive copies keep each file's mode via tar). `--mode <octal>`
overrides it for a single-file upload; an upload from stdin has no local mode and
gets the machine's default (644) unless `--mode` is given.

Path rules on the remote side (after `:`):
- Absolute (`/etc/...`) → used as-is
- Tilde (`~/file` or `~`) → expands to `/home/boxd/...`
- Relative (`file`, `subdir/file`) → prefixed with `/home/boxd/`
- Recursive (`-r`): the source directory is copied **into** the destination, keeping its name, whether or not the destination exists and with or without a trailing slash: `cp -r ./site myvm:www` gives `/home/boxd/www/site/...`. To get the contents straight into `~/site`, copy to the parent: `cp -r ./site myvm:~`.
- Root-owned places (`/etc`, `/opt`, `/usr/local`): the copy runs as the user `boxd` and gets "Permission denied". Upload to `/tmp`, then move it with sudo: `boxd machine cp ./app.conf myvm:/tmp/app.conf && boxd machine exec myvm -- 'sudo mv /tmp/app.conf /etc/app.conf'`.

Max file size: 1 GiB per `cp` on the in-VM path. The laptop CLI streams both directions (uploads above 1 MiB, downloads always) with no byte cap. You cannot copy directly between two machines — download to local first, then upload.

## Connecting interactively

```bash
boxd machine connect myvm                           # Interactive shell in the machine (PTY over the API)
boxd machine ssh myvm                                # `ssh` is the alias for connect
ssh myvm.boxd                                        # Or SSH directly via the ~/.ssh/config alias
```

`machine connect` opens an interactive shell directly (it needs a real terminal; for automation use `machine exec`). The CLI keeps a `<vm>.boxd` host alias (with the per-machine port) in `~/.ssh/config` in sync automatically on every `list`/`new`/`fork`/`remove`/`rename` (and `auth login`; the background service also keeps it fresh) — so `ssh myvm.boxd` and SSH-aware editors (Cursor, VS Code, Zed) work with no extra step.

**SSH on or off.** A new machine has SSH on. `boxd machine config set myvm ssh off` (or `--no-ssh` on `new`) turns it off: nothing answers SSH for the machine, on its public address or your org's network, and the SSH sessions open to it are closed. `machine connect`, `machine exec` and the console's terminal don't use SSH and keep working. The port stays the machine's, so `ssh on` brings back the same address and the `~/.ssh/config` entry needs no change. A fork or snapshot restore keeps the source's setting unless `--ssh` / `--no-ssh` is given. `boxd machine get myvm` shows `ssh: off` while it is off. It can't be changed from inside the machine.

**RDP (Windows machines).** A Windows machine is reached over RDP on a port of its own, as a Linux one is over SSH, signing in as `Administrator`. boxd never stores that password and never shows it in connection details: `machine rdp` says whether one was set, and `machine rdp reset-password` makes a new one, sets it in the machine and prints it once (the only command that prints a password; the one before stops working). `boxd machine config set mywin rdp off` (or `--no-rdp` on `new`) closes the port and the RDP connections open to it; the port stays the machine's. It can't be changed from inside a machine.

```bash
boxd machine rdp mywin                               # Address (host:port), user, RDP on/off, whether a password is set
boxd machine rdp mywin --rdp-file mywin.rdp          # Also write a .rdp file for an RDP client: the address and the user, never a password
boxd machine rdp reset-password mywin                # New Administrator password, printed once; store it, boxd doesn't keep it
```

A Windows machine also takes `machine connect` (PowerShell), `machine exec` (the command runs as PowerShell; `--env` sets `$env:` variables, `--timeout` is kept by the CLI) and `machine cp` (relative paths start in `C:\Users\Administrator`, `mywin:C:\path` names an absolute one, no `--mode`). Its fork is a copy of its disk booted as a new machine (about a minute, no memory or running programs), and its checkpoints hold the disk only (a restore boots it cold). No desktop or computer use.

## Driving a machine's desktop (computer use)

Screenshots, mouse and keyboard on a machine's desktop (the one the console's
Desktop view shows), for agents and scripts. The desktop starts on demand.

```bash
boxd machine computer myvm screenshot -o screen.png      # --format jpeg|webp, --max-width/--max-height, --crop X,Y,W,H
boxd machine computer myvm click 640 400                 # --button right, --double, --triple, --modifiers ctrl+shift
boxd machine computer myvm type "hello world"            # `-` reads the text from stdin
boxd machine computer myvm key ctrl+l                     # Return, alt+Tab, ctrl+shift+t ...; --repeat N, --hold-ms MS
boxd machine computer myvm scroll 640 400 --down 5        # wheel clicks; --up/--left/--right
boxd machine computer myvm drag 100 100 400 300           # through more points: X Y X Y ...
boxd machine computer myvm move 10 10                     # also mouse-down, mouse-up, wait MS, cursor
boxd machine computer myvm click 640 400 --screenshot after.png --delay 500
boxd machine computer myvm cursor --json                  # {"screen": {...}, "cursor": {...}}
boxd machine computer myvm screen-size 1280x800           # hold the screen at this size; --release lets go
```

Coordinates are screen pixels from the top left. A desktop nobody has opened is
1280x800; while someone watches it in the console, the screen is the size of
their window. Every screenshot and `--json` report the current size; scale
coordinates read off a scaled-down screenshot back up before clicking.

An agent should hold the screen with `screen-size` so that someone opening the
Desktop view doesn't resize it mid-run: viewers then see it scaled to fit. It
lasts until `--release` or the desktop restarts, and the viewer can release it
too. The Python and TypeScript SDKs have the same calls plus adapters for
Claude's computer use tool and OpenAI's computer-use model, which hold the
screen at 1280x800 until you call `release`.

## Publishing ports

Every machine is live at `https://name.boxd.sh`, forwarding to its default port. Publish more ports as HTTPS subdomains or raw TCP/UDP forwards — all under `machine proxy`.

```bash
boxd machine proxy list                             # All published ports for your machines (alias: ls)
boxd machine proxy list --vm myvm                   # Filter by machine
boxd machine proxy add api --vm myvm --port 3001    # HTTPS subdomain: api.myvm.boxd.sh → 3001
boxd machine proxy add --vm myvm --port 5432 --raw          # Raw TCP forward on an allocated public port
boxd machine proxy add --vm myvm --port 5432 --raw --udp    # UDP instead (add --tcp --udp for both). Max 3 raw ports/machine
boxd machine proxy set-port --vm myvm --port 3000   # Change the default proxy target port
boxd machine proxy set-port --vm myvm --port auto   # Auto-detect listening port (80, 443, 8080, 8000, 3000, 5000, 5173)
boxd machine proxy set-port api --vm myvm --port 4000       # Change a named proxy's port
boxd machine proxy remove api --vm myvm             # Remove a subdomain proxy (alias: rm)
boxd machine proxy remove 5432 --vm myvm            # Remove a raw forward by its machine port
boxd machine proxy set-auth --vm myvm --auth on     # Require a boxd sign-in on the default proxy
boxd machine proxy set-auth api --vm myvm --auth inherit    # Follow the org default (manage defaults proxy-auth)
boxd machine proxy add api --vm myvm --port 3001 --auth on  # Create one that requires a sign-in
boxd machine proxy set-auth api --vm myvm --preflight on    # Answer CORS preflights from the machine's other addresses
```

`proxy add` for a subdomain waits until its HTTPS URL answers: up to 90 s for a machine's first subdomain, which needs a new certificate, and up to 10 s for later ones, which share it. When the org has an active wildcard domain (`manage domain`), it also prints and waits for the URL under that domain. `--no-wait` returns at once; `--json` reports `"ready": true|false` (`null` with `--no-wait`) and `"org_domain"` (`null` without a wildcard domain).

`--port auto` is only valid for the **default** proxy (omit the name). `proxy list` shows both subdomain proxies (`kind` = `default`/`web`) and raw forwards (`kind` = `tcp`, `udp`, or `udp + tcp`) in one table.

**Sign-in.** A web proxy can require a boxd sign-in (`--auth on`): only people signed in to boxd who can reach the machine (its owner; any org member when it is shared) get through, checked again on every request. Browsers are sent to the console to sign in. Scripts, webhooks and agents send a boxd credential as `Authorization: Bearer`: a member API key or a machine token (`machine token`) that names the machine; it acts as its user and is removed before the app sees the request (an org key gets a 401, no access a 403). Anything else gets a `401` with `x-boxd-proxy: auth-required`, and nothing wakes the machine. A browser signs in once per address, and logging out of the console ends every sign-in. `set-auth --preflight on` makes boxd answer CORS preflights (which never carry cookies) from the machine's other addresses itself, so a page on `web.<vm>` can call `api.<vm>` with the visitor's sign-in; preflights never reach the app, and other origins are refused (give those callers a bearer credential). The app sees the visitor in `X-Boxd-User-Id` and `X-Boxd-User-Email` (client-sent copies are always removed). Each proxy is `on`, `off` or `inherit`, which follows the org's default (`manage defaults set proxy-auth on|off`, org admins) at once. The default proxy's setting also covers `www.<vm>`.

- `machine proxy list --json` → `[{"name","kind","address","port","sign_in"}, ...]` (`sign_in`: `on`, `off`, `on (org default)`, `off (org default)`, or `-` for a raw forward)
- `machine proxy set-auth --json` → `{"name","vm","auth","auth_setting","auth_source","auth_preflight"}` (`auth`: whether it requires a sign-in now; `auth_setting`: `on`/`off`/`inherit`; `auth_source`: `proxy` or `org`; `auth_preflight`: boxd answers CORS preflights from the machine's other addresses). `--auth` and `--preflight` each change only their own part; give at least one.

## Custom domains

Point your own domain at a machine, or give the whole org a wildcard domain.

```bash
boxd machine domain add app.example.com --vm myvm --confirm   # -y also works
boxd machine domain list                                      # the active org's; alias: ls
boxd machine domain remove app.example.com                    # alias: rm

boxd manage domain set preview.mysaas.com --confirm   # org-wide, admin only — covers <machine>.preview.mysaas.com
boxd manage domain get                                 # any member can read
boxd manage domain clear                               # admin only
```

Both print the DNS records to add (an A record at the machine's public IP
and a wildcard CNAME at `<machine>.boxd.sh` for `machine domain`, or the NS
records to delegate to boxd's nameservers for `manage domain`; for a whole
domain such as `mysaas.com`, `manage domain` says to set its nameservers at the
registrar instead) and require
`-y/--confirm` in scripts (interactive terminals get a "press Enter once
you've added them" prompt instead, not a y/N question — there's nothing to
answer no to) — verification starts the moment the command runs, so only
pass it once the records/delegation are actually in place. Checking before
they exist risks a
public DNS resolver caching the "not found" answer, delaying verification
after you do set them. A background check then verifies DNS and issues
certs automatically, then flips `status` to `active`. `machine domain
list`/`manage domain get` show `status` and `last_error`.

## Environment variables & secrets

Persist values into your machines without baking them into images or passing `-e` on every call. Plain vars are cleartext and readable back; `--secret` seals a value at rest (write-only). Both are injected for you — into `machine exec` commands and your SSH/interactive shells (and login shells, via `/etc/profile.d/boxd-env.sh`).

```bash
boxd env set API_BASE https://api.example.com       # create or update a cleartext var
boxd env set OPENAI_KEY sk-... --secret             # create or rotate a sealed secret (never readable back)
boxd env list                                       # NAME / VALUE / SCOPE — secrets show (sealed) (alias: ls)
boxd env remove API_BASE                             # delete (alias: rm; --scope disambiguates in an org context)
boxd env scope OPENAI_KEY shared --from private      # move a secret to another org scope (value preserved)
```

- **plain vs secret.** A plain var is stored and shown in cleartext (`env list` prints the value). A `--secret` var is sealed at rest and **write-only** — there is no command to read it back, and `env list` only shows `(sealed)`. Both inject the same real value into the machine; use `--secret` when you don't want the value sitting in cleartext.
- **Precedence.** A per-command `machine exec -e KEY=VAL` overrides a stored var of the same name. A plain var and a secret can't share the same name **and** scope — last write wins.
- **Scope.** `--scope all|shared|private` only matters after you switch to another org (see Organizations below) and picks which of that org's machines receive the var: `shared` (default) → machines shared with the org, `private` → your private org-billed machines, `all` → both. When you have not switched (your own org, the default context) a var is yours (private), and `--scope shared` or `--scope all` is refused: name the org with `--org <org>` or run `boxd auth switch <org>` first. `env scope` takes the new scope as a positional plus an optional `--from <old-scope>` (defaults to the scope `env list` shows for it; needed only when the name is in more than one).
- **In an org, pick the scope for the machine you mean.** The default there is `shared`, so a secret set for the user's own (private) machine reaches nothing until it has `--scope private`; `env list` shows each var's scope. Check what the machine sees with `boxd machine exec <vm> -- printenv NAME` (a host-bound secret shows its `bxds_…` placeholder). Variables are injected when a command or shell starts, so run the app's command again (or restart its service) after setting one.
- **Host-bound secrets (`--domains`).** `boxd env set STRIPE_API_KEY "$STRIPE_API_KEY" --secret --domains api.stripe.com` (plus `--scope private` in an org, for your own machines) binds the secret to the hosts it may be sent to (repeatable or comma-separated; `*.example.com` works). The machine only ever gets a placeholder (`bxds_…`); boxd substitutes the real value into HTTPS requests to those hosts (URL, headers, body) and scrubs it from their responses, so code on the machine, or anything that reads its environment, never holds the key. Use it for any API key whose host you know. `--replace-in headers` (any of `url`, `headers`, `body`; default all three) limits where in those requests the value is replaced, so it can't be written into a request body the host would publish; in the other parts the placeholder is sent as it is. Setting the value again without `--domains` or `--replace-in` keeps them; `--no-domains` removes both. Only for `--secret`.
- **Keep the value off the command line.** Pass it by reference (`"$STRIPE_API_KEY"`) or let the CLI prompt for it (omit VALUE in a terminal), never typed out: a literal ends up in shell history and in logs.
- **Names** must be valid POSIX env identifiers; the `BOXD_*` prefix is reserved.
- `env list --json` → `[{"name","value","scope","domains","replace_in"}, ...]` (`value` is `(sealed)` for secrets; `domains` is empty for an unbound one; `replace_in` is empty unless it is fewer than all three parts).

### Push a local .env file to a machine

`boxd env set` manages **account-wide** vars injected into every machine. To put a literal **.env file** on **one** machine (e.g. the `.env` your app reads from its repo dir), use `env push`. It targets any **existing** machine (make one first with `boxd machine new`):

```bash
boxd env push myvm --file .env --dest ~/myapp/.env  # upload + chmod 600
boxd env push myvm                                  # defaults: --file .env, --dest ~/.env
boxd env push myvm --file .env.production --dest ~/myapp/.env.production
```

- `--dest` defaults to `~/<basename of --file>`; accepts `~`/relative (under `/home/boxd`) or absolute; parent dirs created automatically.
- `--mode` (default `600`) sets the file mode after upload.
- Refuses files with zero `KEY=VALUE` lines unless `--force`.
- `--json` prints `{"vm","dest","vars","bytes","mode"}`.

## Organizations & sharing

If you're a member of an organization, you can switch your working context and share machines with the org. **The org pays for any machine created in its context; sharing it with the whole org is a separate, explicit step** — by default an org machine is private to you.

**Every account works in exactly one org at a time — the active context.** You always belong to at least your own org (created at signup); joining a team adds more. The active context is a **per-device** selection the CLI persists locally (`~/.config/boxd/active_org`) — it is *not* synced to the server, and the web console keeps its own separate selection, so switching in one place does not switch the others. Until you switch, it's your own org.

```bash
boxd auth                               # Show identity + the orgs you belong to (active one marked)
boxd auth switch myorg                  # Switch the active context (multi-word names need no quotes)
# (boxd auth login --continue SESSION completes a sign-in started in the web console - the console shows the exact command)
boxd machine new --shared               # Create a machine shared with the whole org
boxd machine share myvm                 # Share myvm with its org (visible to every member)
boxd machine unshare myvm               # Stop sharing: private to you again, org still pays
boxd manage billing                     # The active org's quota + usage (--open opens the Stripe portal; it only works when you have not switched to another org, other orgs' billing is managed in the console)
boxd manage usage                       # Admin only: each machine's time running/standby/hibernated and cost, last 28 days
boxd manage usage --since 7d            # --since takes 24h / 7d, a UTC date or time (2026-09-01, 2026-09-01T14:30Z) or unix seconds; --until likewise
boxd machine usage myvm                 # Admin only: one machine's usage and cost over its life (a deleted machine is found by name or id too; if several deleted machines shared the name, the error lists their ids)
boxd manage billing activity            # Admin only: what changed the balance, last 28 days, newest first: top-ups, credits, daily UTC usage (--granularity day|15m, --since/--until, --limit N, --all; --json lists server entries)
boxd manage size                        # The org's default machine size (any member)
boxd manage size set --vcpu 1 --memory 4G   # Admin only: what new machines get when no size is picked (1 vCPU/4G, 2/8G, 4/16G, or 8/32G)
boxd manage machine-limit               # The org's machine limit, machines in use, and any open request for more (any member)
boxd manage machine-limit request --max-vms 100 --message "CI runners"   # Owner only (login or their API key): ask for a higher limit; one open at a time, emailed when it changes
boxd manage backups                     # The org's default backup schedule (any member)
boxd manage backups set --period 24h --retention 30d   # Admin only: what new machines get unless the machine sets its own schedule
boxd manage backups clear               # Admin only: new machines get no schedule by default
boxd manage snapshots                   # How many versions of each snapshot the org keeps (any member)
boxd manage snapshots set --keep-versions 3   # Admin only: keep each snapshot's current version and the 2 before it (1 to 10). Lowering it deletes the older versions for good: it says how many and asks first (-y in scripts)
boxd manage snapshots clear             # Admin only: follow the platform's count again (the current version only, unless the cluster's operator changed it)
boxd manage defaults                    # The org's defaults for per-machine settings, same keys as `machine config` (any member)
boxd manage defaults set idle.ignore-outbound on   # Admin only: new machines start with it on, also set on the existing machines and snapshots you can manage (yours and shared ones)
boxd manage defaults set idle.ignore-outbound on --new-only   # Admin only: the same, but existing machines keep their own
boxd manage defaults clear idle.ignore-outbound   # Admin only: new machines follow the platform's setting again (off unless changed)
boxd manage defaults set bot-protection sleep_only   # Admin only: the bot protection new machines start with (on, sleep_only or off), also set on your existing machines (off ones stay off)
boxd manage defaults set bot-protection on --new-only   # Admin only: the same, but existing machines keep their own
boxd manage defaults clear bot-protection   # Admin only: new machines follow the platform's setting again
boxd manage defaults set rdp off            # Admin only: new Windows machines start with RDP off, also set on the existing ones you can manage (--new-only leaves those)
boxd auth org new "My Team"             # Create a new org. You become its owner+admin and active context switches to it
boxd auth org rename "New Name"         # Rename the active org (admin only)
boxd auth org members                   # List the active org's roster + pending invites with their email status (invites shown to admins only; --json gives admins each member's "machines" the org pays for)
boxd auth org invite dev@example.com --role member   # Admin only: invite by email. Prints the accept link and says whether it was emailed; if not, share the link yourself
boxd auth org revoke-invite <token>     # Admin only: revoke a pending invite
boxd auth org remove-member <user_id> -y   # Admin only: remove a plain member (owners/admins: use boxd-ctl instead). Refused while they own machines the org pays for, naming them
boxd auth org remove-member <user_id> --delete-machines -y   # Also delete every machine they own that the org pays for, shared and private (permanent; in a terminal it asks instead)
boxd auth org set-role <user_id> admin     # Admin only: promote a member to admin, or demote with `member`. Demoting another admin is owner-only; you can always demote yourself. Refused for the org owner
```

## Regions

Machines, snapshots and disks live in one region. Your account, orgs, keys, env vars and billing live in the home region and work everywhere with one login. Home is always enabled; boxd enables other regions for an org on request. Outside a federation (one region) this section changes nothing.

```bash
boxd manage regions                     # The regions and the active org's state in each (enabled, requested, available)
boxd manage regions request nyc         # Admin only: ask boxd to enable a region for the org
boxd manage regions default nyc         # Admin only: where new machines and disks go (`none` clears it)
boxd machine new web --region nyc       # Create in a region; machine, snapshot and disk commands take --region
boxd machine connect web.nyc            # <name>.<region>: the machine web in nyc, as with --region nyc
BOXD_REGION=nyc boxd machine list       # Or set it for a shell; `boxd config set region nyc` keeps it
boxd machine list --region all          # Every enabled region in one table, with a REGION column (--json: one array, each row with its "region")
boxd manage domain set preview-nyc.mysaas.com --region nyc -y   # The org's wildcard domain in nyc: each region has its own
boxd manage domain get --region all     # The org's wildcard domain in every region
boxd teams set-default-snapshot myteam base.nyc   # A team's default snapshot in nyc: each region has its own
ssh web.nyc.boxd                        # SSH to a machine in nyc (home's machines stay `<vm>.boxd`)
```

The machine limit applies in each region: the org may have that many machines in every region it has, and `manage machine-limit` shows each region's count.

An org's wildcard domain covers its machines in one region, and each region can have its own, delegated to that region's nameservers (`manage domain set` prints them). One region's domain can't be the same as, inside or around another region's: use names side by side, such as `preview.mysaas.com` and `preview-nyc.mysaas.com`.

Without `--region`, a command uses `BOXD_REGION`, else `boxd config set region`, else the org's default region, else the closest of the org's regions. A name that ends in one of the org's enabled regions (`web.nyc`, `base.nyc`) means that machine, snapshot or disk in that region; with a `--region` that names another region, the command fails. Two machines with the same name in two regions: `web` is the one in the current region, `web.nyc` the one in nyc. A list notes what the org has elsewhere ("3 more in nyc"). A name the current region does not have is looked up in the others: the error names the region and repeats your command with `--region` set. The `~/.ssh/config` sync adds `<vm>.<region>.boxd` for the machines in the org's other regions, each with that region's address, port and host key.

## Teams

A team is an org-scoped sub-group of members, with an optional default snapshot new team machines boot from.

```bash
boxd teams new "Engineering"            # Create a team in the active org (org admin/owner only)
boxd teams list                         # Teams you can see: every team for an org admin/owner, else just your own
boxd teams get myteam                   # Roster + default snapshot
boxd teams add-member myteam <user_id>  # Team-admin only; user must already be an org member
boxd teams remove-member myteam <user_id>
boxd teams set-role myteam <user_id> admin
boxd teams set-default-snapshot myteam my-snapshot   # Must be a SHARED snapshot: one saved from a shared machine (`machine share <vm>`, then `snapshots save <vm> <name>`)
boxd teams set-default-snapshot myteam --clear        # Clear the default
boxd teams destroy myteam -y
```

With several regions, a team is the same everywhere but its default snapshot is per region, like snapshots: `teams list`, `teams get` and `teams set-default-snapshot` act in the current region (`--region`, or a snapshot name such as `base.nyc`), and `teams list --region all` shows every region's default.

Credits-billed orgs (the default for new signups) don't have a Stripe subscription — `boxd manage billing` instead shows the current balance in the org's billing currency (`Credits: €X.YZ` or `Credits: $X.YZ`; `--json` carries `currency`, `balance_micro` and `accruing_micro`). Top up from the web console; the first top-up is doubled, and auto top-up (switched on when a payment method is added; change or disable it under Billing) recharges the org's configured amount (20 by default) once the balance drops below the low-balance threshold (2.50 by default), in that same currency.

Usage costs (`manage usage`, `machine usage`) are estimates at the org's current rates; `manage billing activity` is what was actually charged (daily UTC `usage_charge` summaries by default, or individual 15-minute charges with `--granularity 15m`, plus top-ups and credits; today's daily entry grows until the UTC day finishes, so polling clients replace by `entry_id` rather than adding amounts). Both are for org owners and admins, and work with an API key issued for the org, but not from inside a machine (there, `boxd machine usage` shows that machine only). Metering lags by up to ~25 minutes: `complete` is `true` on a machine once all its usage in the window is in (it was deleted and has settled, or the window is in the past), and on the org once every machine is. The text output says `(estimated)` until then. To record what a machine cost after deleting it, wait for `complete`.

A machine is born into the org you created it in and never moves between orgs — `share`/`unshare` flip its visibility within that org.

In an org context, `machine new` creates a machine **billed to the org but private to you**; `--shared` makes it visible to the whole org from birth. `machine list` shows a `sharing` column (`shared`/`private`).

When a user asks to **"make a machine public"**, they almost always mean **share it with their whole organization** (`machine share`) — not expose it to the internet (the `*.boxd.sh` URL is already public). It's about which org members can reach the machine.

**Who can do what:**
- **Share / unshare** a machine: the machine's **owner** only.
- **Connect** to a shared machine: any member of the org. A private machine is reachable only by its **owner**.
- **Invite / remove members**: org admin, via `auth org invite` / `auth org remove-member` (owner/admin removal is operator-only — `boxd-ctl`). A member who owns machines the org pays for leaves only with `--delete-machines`, which deletes them; `-y` alone never deletes a machine. **Change an existing member's role**: org admin, via `auth org set-role` (demoting another admin: owner only). **Raise the org quota**: operator only, not a `boxd` CLI command. (The org's *default machine size* within the quota IS CLI-settable: `manage size set`, admin only.) The org's owner can *ask* for a higher machine limit: `manage machine-limit request --max-vms N [--message "why"]`; another can't be sent until the limit changes, and the owner is emailed when it does.

**Sharing a machine wipes its in-VM agent logins.** The moment a machine becomes shared (or is moved back out), boxd deletes the agent credentials inside it — `~/.claude/.credentials.json`, `~/.codex/auth.json`, `~/.gemini/antigravity-cli/antigravity-oauth-token`, `~/.local/share/opencode/auth.json` — so an owner's personal login isn't left readable to other members. The machine's GitHub token switches to the org's GitHub App token. An agent **running inside** a machine you share is **logged out immediately** — don't share out from under an agent mid-task.

**Forking a shared machine gives you a private fork.** By default `machine new --fork <shared-vm>` creates a fork **private to you** — the org keeps paying but only you can reach it, so your own agent logins work again. Its env vars follow: the fork's login profile is rewritten with your `private` vars and the org's `all` ones, without the `shared`-scoped ones. Processes that were already running when you forked keep the environment they started with. Pass `--shared` to keep the fork visible to the whole org.

## Integrations

Connect an account once and it is available on your machines. OAuth runs as a device flow with no localhost callback, so it works from any terminal:

```bash
boxd manage integrations                                    # List integrations + connection status
boxd manage integrations connect claude                     # Sign in Claude Code on your private machines
boxd manage integrations connect claude --remote-control    # ...and show them in the Claude apps (Remote Control)
boxd manage integrations set claude remote-control off      # Turn Claude Code's Remote Control off (or `on`)
boxd manage integrations connect codex                      # Sign in Codex on your private machines
boxd manage integrations connect antigravity                # Sign in Antigravity (`agy`) on your private machines
boxd manage integrations connect git                        # Sign in with GitHub: git and gh work on your machines
boxd manage integrations connect github                     # The GitHub account that automations and `run` act as
boxd manage integrations connect linear                     # Any other toolkit: linear, slack, notion, ...
boxd manage integrations connect linear --scope billing     # Share it with the whole org, under a name
boxd manage integrations disconnect linear                  # Remove your own connection
boxd manage integrations disconnect linear --scope billing  # Remove a shared one
```

`claude`, `codex` and `antigravity` (`agy`) sign your coding agents in once per org: every private machine you have there is then signed in, and boxd keeps the login fresh. `connect codex` shows a one-time code to enter in the browser. `connect claude` and `connect antigravity` ask you to paste back a code shown after authorizing; without a terminal they print the URL, and `--code '<code>'` finishes it. `boxd agent harnesses <vm>` shows whether a machine gets your sign-in (shared and isolated machines never do: give them an API key as a secret). The same works inside a machine with its own `boxd`, for that machine's org.

**Claude Code's Remote Control** is off by default. Turn it on (`connect claude --remote-control`, `set claude remote-control on`, or the Claude Code card in the console) and every private Linux machine of yours in the org shows up in the Claude apps (claude.ai, the desktop app, the mobile app), so you can start Claude Code sessions on it from there. A machine running it doesn't go to sleep on its own: it keeps running until you stop it or turn Remote Control off. Disconnecting Claude turns it off. Delete a machine while it's running (or turn Remote Control off first) so it leaves the Claude apps; a machine deleted while hibernated can stay listed there.

`git` and `github` are two separate integrations. `git` is your GitHub sign-in for `git` and the `gh` CLI on your private machines. `github` is the account that automations and the `run` CLI act as. Connect both if you want both.

Press Tab after `connect` to complete the names (`boxd completions --install` sets that up). `connect` with no name lets you pick from the list.

`connect` opens the URL in your browser (and prints it), then waits until you authorize. The credential is exchanged and stored server-side, so the CLI never sees the OAuth secret. To replace a toolkit connection, disconnect it first.

Integrations are fenced to one org and never cross an org boundary. Your own connection serves your private (unshared) machines and your automations in the active org. A toolkit connected with `--scope <name>` is shared with the whole org, and automations pick it by that name. Git on shared machines comes from the org's GitHub App installation, which an admin installs from the console's Integrations page (`boxd manage integrations connect github-app` opens it).

On a machine, the same toolkit connections are made with `run auth <toolkit>` and listed with `run list`.

**How the token reaches the machine, and the isolation trade-off.** On a normal machine the connected credentials are delivered through the in-VM metadata endpoint and short-lived on-disk caches (`/run/boxd/*-token`, owner-readable, 5-minute TTL) — so *any code you run in that machine* can use them, including code you don't trust. `boxd machine new --isolated` opts out entirely: an isolated machine has **no metadata endpoint, no in-VM `boxd` CLI, and no integration tokens**. Use `--isolated` whenever the machine runs untrusted code.

## Per-machine settings

Auto-suspend and auto-hibernate timeouts live under `machine config` (backups.period/backups.retention live there too — see "Backups" above).

```bash
boxd machine config list myvm                       # Show all settings for a machine
boxd machine config get myvm auto-suspend.timeout   # Read one setting
boxd machine config set myvm auto-suspend.timeout 0     # Disable auto-suspend
boxd machine config set myvm auto-suspend.timeout 300   # 5 min
boxd machine config set myvm auto-hibernate.timeout 600 # Cold hibernate after 10 min idle
boxd machine config get myvm bot-protection             # Which mode the machine has: on, sleep_only or off
boxd machine config set myvm bot-protection on          # Browser check on every request, running or asleep
boxd machine config set myvm bot-protection sleep_only  # Browser check only when a request would wake it
boxd machine config set myvm bot-protection off         # No browser check at all
boxd machine config set myvm delete-after 2h            # Delete it 2h from now; setting it again replaces the timer
boxd machine config set myvm delete-after "0 18 * * *"  # ...or at the next 18:00 UTC (a cron expression)
boxd machine config set myvm delete-after off           # No timer
boxd machine config set myvm ssh off                    # Nothing answers SSH for it; open SSH sessions close (`ssh on` reverses it)
boxd machine config set mywin rdp off                   # A Windows machine: nothing answers on its RDP port; open RDP connections close (`rdp on` reverses it)
```

**Bot protection** has three values. `on`: every HTTPS request to `myvm.<domain>` or `www.myvm.<domain>` must first pass a quick browser check, whether the machine is running or asleep, so crawlers can neither wake it nor keep it awake. `sleep_only`: only a request that would wake a suspended or hibernated machine is checked; while it runs, everything goes straight through. `off`: no check. Non-browser clients (webhooks, API callers, `curl`) can't pass the check, so with `on` they don't reach the machine on those two hostnames: give them a named proxy (`api.myvm.<domain>`) or a custom domain, which are never checked, or use `sleep_only`. Forks and snapshots keep the setting. Don't assume which value a machine has: read it with `machine config get`. An org admin can choose what new machines in the org start with: `boxd manage defaults set bot-protection <value>`. It also changes the existing machines they can manage (their own and the org's shared ones), except machines whose bot protection is off; add `--new-only` to leave existing machines as they are.

You can also set both at creation: `boxd machine new --auto-suspend-timeout=SECS --auto-hibernate-timeout=SECS`. Auto-hibernate defaults to **4 hours** of idle (a fresh machine shows `auto-hibernate: 14400s`); auto-suspend is **off** by default (a fresh machine shows `auto-suspend: off`); a fork inherits its source's setting.

### Auto-suspend (standby) and auto-hibernate

A machine goes to standby or hibernates after its timeout passes with no network traffic in either direction, so a process that calls out every few minutes keeps it awake. CPU work, disk work and local timers don't count, and the machine's own DNS, NTP and DHCP traffic is ignored. With `idle.ignore-outbound` on, only connections opened to the machine count. A hibernated machine wakes only on a new connection through boxd (HTTPS or SSH, including over the org's tailnet, or `boxd machine exec`), not on a raw exposed port and not on its own cron jobs. `boxd machine get myvm` shows the timeouts; 0 (shown as `off`) means it never sleeps.

Machines go into **standby** after N seconds of no TCP/UDP traffic in either direction; outbound traffic (polling, downloads, API calls) resets the idle clock just as inbound does, and the same clock drives auto-hibernate. It is off by default (a fresh machine shows `auto-suspend: off`), and a fork inherits its source's setting; set it per machine at creation with `--auto-suspend-timeout` or later with `machine config set`, and check the effective value with `boxd machine get`. Standby machines consume zero CPU/memory but their disk and IP are preserved. Wake-up from standby is sub-millisecond and fires on the first inbound packet (SSH, HTTP, even a TCP SYN). A hibernated machine has no process left to see a packet: besides the connections above, `boxd machine wake` and a `run` schedule coming due wake it, and a direct connection from another machine over the private network does not. For a background worker that only talks outbound and should sleep between jobs, `machine config set <vm> idle.ignore-outbound on` (or `--idle-ignore-outbound` on `new` / `fork`) makes only connections opened *to* the machine (SSH, HTTPS, another machine) reset the clock and wake it from standby, for auto-suspend and auto-hibernate alike; it applies to a running machine at once, survives fork and snapshot restore, and shows in `boxd machine get` as `idle-ignore-outbound`. An org admin can make it the default for new machines with `manage defaults set idle.ignore-outbound on`, which also sets it on the existing machines and snapshots that admin can manage (their own and shared ones, never another member's private machine); `--new-only` leaves existing machines as they are. With an org default on, `--idle-ignore-outbound=off` on `new` keeps one machine out of it.

**The trap:** CPU-only work without network activity (training runs, encodes, batch jobs, cron without network I/O) looks idle and gets suspended or hibernated mid-work. Clocks freeze while the machine sleeps, so its cron jobs and systemd timers do not fire and do not wake it (`run` schedules do). If a machine needs to keep running, set `auto-suspend.timeout` and `auto-hibernate.timeout` to `0` (above) and verify with `boxd machine get myvm` (shows `auto-suspend: 300s` or `off`, and the same for `auto-hibernate`).

### Auto-destroy

`--auto-destroy-timeout=SECS` (create/fork only, no `machine config set` equivalent) permanently destroys the machine N seconds after it (re)starts running — the timer resets on every restart/wake (from standby or hibernate), it does not track idleness the way auto-suspend/auto-hibernate do. Unlike suspend/hibernate this is **not reversible**. 0 or omitting it disables auto-destroy (the default). Check the effective value with `boxd machine get myvm` (shows `auto-destroy: 86400s` or `off`).

### Delete-after

A **delete-after timer** permanently deletes a machine at a wall-clock deadline, enforced by the platform, so it fires whatever state the machine is in, standby and hibernated included. Prefer it over auto-destroy for throwaway machines: auto-destroy counts from each (re)start and resets on every wake, while a delete-after deadline is fixed until you change it.

- Set it at creation (`--delete-after` on `new` / `fork`) or any time with `machine config set <vm> delete-after <value>`. The value is a duration (`3600`, `90m`, `2h`, `1h30m`, `7d`) or a cron expression whose next match (UTC) is the deadline (`"0 18 * * *"`, `@daily`; anything with a space or starting with `@` is cron). A cron timer fires once, at that match.
- Setting it again **replaces** the timer, so a job can keep extending its own lease; `off` or `0` clears it.
- A **fork** gets a fresh copy of its source's timer, counted from the moment of the fork (a cron timer: its next match after the fork). Pass `--delete-after` on the fork to override it, `0` for none. A snapshot restore starts with none.
- `machine get` shows `delete-after: in 1h 59m (2026-10-05T14:00:00Z)` (plus `cron "…"` if set by cron), and `machine list` has a `TTL` column. Deletion happens within ~15s of the deadline.
- Only set or shorten a timer when the user asked for the machine to go away: deletion is permanent, disk included.

## CLI settings

`boxd config` persists laptop-side CLI settings.

```bash
boxd config list                        # api-url, region, client-utils.enable, daemon.enable, telemetry.enable
boxd config set region nyc              # The region machine commands use when --region and BOXD_REGION are not given
boxd config get api-url                 # Read one
boxd config set api-url https://boxd.sh # Persist the API server (flag/env still override)
boxd config set client-utils.enable true    # Enable the clipboard/files/browser bridge for this device
boxd config set client-utils.enable false   # ...and disable the bridge (daemon keeps running in thin mode)
boxd config set daemon.enable false     # Stop + remove the background service entirely
boxd config set telemetry.enable false  # Stop sending usage data (DO_NOT_TRACK=1 also turns it off)
```

A small per-user background service keeps `~/.ssh/config` machine aliases fresh (thin mode - on by default). `client-utils.enable` additionally lets tools inside your machines reach this device (clipboard, files, browser); turning it off drops that bridge but keeps the thin service. `daemon.enable false` removes the service entirely. The CLI sends usage data (the commands run, never their arguments or output, how long they take and how they fail) to the cluster it talks to; `telemetry.enable false`, `BOXD_TELEMETRY=0` or `DO_NOT_TRACK=1` turns it off.

## Delegating work to in-VM agents

### Coding agent sessions: `boxd agent`

`boxd agent` (same as `boxd machine agent`) runs Claude Code, Codex or Antigravity in a machine as a **session**: one conversation with one agent. Each message runs as a **turn**, one at a time, and everything a turn does (the reply as it is written, tool calls and their results, the plan, token usage, how it ended) comes back as **events** numbered by `seq`. The agent runs in the machine and keeps working when the CLI exits or the connection drops; `watch --after SEQ` catches up from the last event seen. Prefer this to `claude -p` over `exec` for anything long or that you want to follow.

```bash
boxd agent harnesses myvm                                   # what myvm can run: claude-code, codex, antigravity (with versions and the --effort levels each takes)
boxd agent run myvm claude-code "Summarize the open issues" --json   # one task start to finish: {reply, reason, error, usage, session_id, harness, model, effort}; exit 0 only when `done`; the session is closed after unless --keep, once any commands the agent left running in the background are done (`closes_when_done` and `background` in the JSON)
SESSION=$(boxd agent start myvm claude-code --cwd /home/boxd/app --json | jq -r .id)   # also --model, --effort, --instructions, -e KEY=VALUE
boxd agent send myvm $SESSION "Build a Flask API on port 8000" --watch   # follow the turn; exit 0 when it ends `done`, 1 otherwise
boxd agent send myvm $SESSION "also add tests" --now        # into the running turn; without --now it queues as a turn of its own
boxd agent send myvm $SESSION "Add a /health endpoint" --timeout 900 --max-steps 100   # limits for the turn it starts
cat task.md | boxd agent send myvm $SESSION -               # the message from stdin
boxd agent watch myvm $SESSION --after 42 --json            # events after seq 42, one JSON object per line, then follow (--no-follow returns)
boxd agent interrupt myvm $SESSION                          # stop the running turn (--clear-queue drops the waiting messages too; --turn N stops only turn N, running or still waiting)
boxd agent get myvm $SESSION --json                         # state (idle/running/closed/failed), turn, queued, last_seq, effort, error
boxd agent list myvm --all                                  # every session, closed and failed ones too (alias: ls)
boxd agent close myvm $SESSION                              # end it; its events stay readable (--when-done: only once its work is done, background commands included)
boxd agent runs [myvm] --since 24h --json                   # finished turns, newest first, from the run history (30 days, deleted machines too), with their agent, model and effort: never wakes a machine
```

- **Run `--watch` and `watch` in the background** (`run_in_background: true`), like any long `exec`: they stream for as long as the turn runs. Stopping them stops the view, never the agent.
- **The machine stays awake while a turn runs**, even with no network traffic, so no idle-timer change is needed for a session. A stop or reboot ends the running turn as `interrupted`; the session stays, and its next message continues the conversation.
- **Right after `machine new`** (or a start), the machine's coding agent service takes a few seconds to come up. The agent verbs wait for it, up to 30 s (a line on stderr says so, not with `--json`), so `boxd new` followed at once by `boxd agent run` works.
- **The agent acts without approvals**, as the machine's user. It gets the machine's env vars and secrets as they are at `start`, plus `-e`. For a key, set `ANTHROPIC_API_KEY` / `OPENAI_API_KEY` / `GEMINI_API_KEY` with `env set ... --secret --domains api.anthropic.com` (or `api.openai.com`, `generativelanguage.googleapis.com`) so the machine only holds a placeholder; without a key the agent uses the Claude / ChatGPT / Google login boxd serves into the user's private machines. Shared and isolated machines have no such login: give them the key, with `--scope shared` for a shared machine and `--scope private` for an isolated one, since a secret set in the other scope never reaches the machine.
- **`--effort LEVEL`** (on `start` and `run`) sets how hard the agent thinks: Claude Code and Antigravity take `low`, `medium`, `high`, `xhigh` or `max`, Codex `minimal`, `low`, `medium`, `high` or `xhigh` (a model may take fewer). `harnesses` lists them; leave it out for the agent's own default (shown as `-`).
- `--max-steps` counts model calls for Claude Code and tool calls for Codex and Antigravity. Sessions belong to the machine: anyone who can exec into it can read and drive them. Isolated machines work from the laptop. OpenCode can't run as a session yet.
- **For one task with its answer back** (a script, an automation, another agent delegating), use `run`: the reply goes to stdout and the progress to stderr, and Ctrl-C stops the turn. Use `start`/`send`/`watch` to follow or steer a longer piece of work.
- The SDKs have the same calls as `boxd.machines.agents` (`run` too); docs: https://docs.boxd.sh/guides/agents

### `claude -p` through exec

Start Claude Code inside a machine non-interactively. Capture the session ID for follow-ups.

> Always redirect stdin with `< /dev/null` when launching `claude -p` via `machine exec`. Otherwise Claude waits 3s for stdin context and prints a warning before proceeding.

```bash
# Start a task — capture session ID
RESULT=$(boxd machine exec myvm -- 'claude -p --output-format json "Build a Flask API on port 8000" --dangerously-skip-permissions < /dev/null 2>/dev/null')
SESSION_ID=$(echo "$RESULT" | jq -r .session_id)

# Follow up on the same session (preserves conversation context)
boxd machine exec myvm -- "claude -p --resume $SESSION_ID \"Add a /health endpoint\" --dangerously-skip-permissions < /dev/null"

# User can resume interactively
ssh myvm.boxd
claude --resume <session_id>
```

Session data persists on the machine's disk across reboots and standby.

### Multi-machine parallel delegation

```bash
boxd machine new task-1 --json
boxd machine new task-2 --json
boxd machine new task-3 --json

# Fan out
boxd machine exec task-1 -- 'claude -p --output-format json "Build auth service" --dangerously-skip-permissions < /dev/null' &
boxd machine exec task-2 -- 'claude -p --output-format json "Build payments API" --dangerously-skip-permissions < /dev/null' &
boxd machine exec task-3 -- 'claude -p --output-format json "Build dashboard" --dangerously-skip-permissions < /dev/null' &
wait

# Each machine is live at https://task-N.boxd.sh
```

## Common workflows

### Deploy a web app

```bash
boxd machine new myapp --json
boxd machine cp -r ./myproject myapp:~                # lands as /home/boxd/myproject (cp -r puts the folder INTO the destination)
boxd machine exec myapp -- 'cd /home/boxd/myproject && pip install -r requirements.txt'
boxd machine exec myapp -- 'cd /home/boxd/myproject && nohup python app.py >/tmp/app.log 2>&1 &'
boxd machine proxy set-port --vm myapp --port 8000
# Live at https://myapp.boxd.sh
```

### Fork for safe experimentation

```bash
boxd machine new myapp-experiment --fork myapp --json
boxd machine exec myapp-experiment -- 'cd /home/boxd/myproject && git checkout feature-branch'
# Test at https://myapp-experiment.boxd.sh
# Keep it or: boxd machine remove myapp-experiment -y
```

### Throwaway machines: delete when the task is done

For fork → run → delete pipelines, give the machine a delete-after timer as a safety net, then have the job delete its own machine as its last step. Self-delete runs **inside** the machine with the in-VM CLI (`boxd machine remove --self`, which always asks y/N, so a script answers it explicitly), or the SDKs' `machines.delete_self(confirm="<its name>")`. From the laptop there is no "self": deleting is `boxd machine remove <vm> -y`.

```bash
boxd machine fork base job-42 --delete-after 2h --auto-suspend-timeout 0 --json   # safety net; 0 keeps a long batch job awake if the source had auto-suspend on
boxd machine cp ./job.sh job-42:/home/boxd/job.sh
boxd machine exec job-42 -- 'chmod +x /home/boxd/job.sh && nohup /home/boxd/job.sh > /home/boxd/job.log 2>&1 &'
# job.sh ends with:  <ship results out> && echo y | boxd machine remove --self
```

`remove --self` returns before the machine shuts down (~2s later), so it can be the script's last line; ship results out (`boxd machine cp` to another machine, git, an upload) **before** it, since the disk goes with the machine. If the job hangs or dies first, the delete-after timer still deletes the machine. Self-delete is refused on machines shared with the org.

### Debug a crashed service

```bash
boxd machine get myapp                              # Is it running or standby?
boxd machine exec myapp -- 'sudo journalctl -u myapp --since "10 min ago"'
boxd machine exec myapp -- 'ss -tlnp | grep 8000'   # Anything listening?
boxd machine exec myapp -- 'curl -s http://localhost:8000'  # Test locally inside the machine
boxd machine proxy list --vm myapp                  # Is the proxy pointed at the right port?
```

## When a call should have worked

If a `boxd` call fails and you believe the call was reasonable (a flag you expected, a value you expected it to accept, an error that doesn't say what to do instead), report it, then carry on with whatever works:

```bash
boxd feedback "asked for 3 vCPUs, expected the nearest size" --error "no machine size has 3 vCPU" -- machine new --vcpu 3
```

The failing command goes after `--`; only its subcommand and flag names are sent, never their values, so tokens, keys and arguments stay on your computer. The CLI version, OS, architecture and your agent's name go with it, and your account if you are signed in (no login is needed). The report reaches whoever runs the cluster the CLI talks to: boxd on boxd.sh, the cluster's operators when it is self-hosted. `--dry-run` prints exactly what would be sent. Nothing is ever sent without the command.

## Shell completions

Tab-completes commands, flags, and your machine/snapshot/org/proxy/key names (fetched live, so `boxd machine connect <TAB>` lists your machines). Set up automatically for zsh/bash/fish by the installer and on `boxd auth login`; to set up manually:

```bash
boxd completions --install        # auto-detects your shell, idempotent
boxd completions zsh              # or: print the raw script yourself
```

## Environment notes

Machines run Ubuntu 24.04. Pre-installed: Docker (no sudo), Python 3 (with uv, pipx), Node.js 24 (via nvm; `node`/`npm`/`npx` are symlinked into `/usr/local/bin` so they also resolve under `machine exec`), Go, git, curl, jq, ripgrep, gh, ffmpeg, headless Chrome, nginx (on port 8000, disabled), Claude Code (`claude`), Codex (`codex`), Antigravity (`agy`). Per-machine: the size picked at create - 1 vCPU / 4 GB, 2 vCPU / 8 GB, 4 vCPU / 16 GB, or 8 vCPU / 32 GB (fixed for the machine's life; `machine resize` changes it) - plus 100 GB copy-on-write disk. Max 100 machines per org by default (every org has its own cap, including the one created at signup; brand-new orgs without a payment method are capped at 2 until one is added).

## References

- Full docs: https://docs.boxd.sh
- Complete agent reference: https://docs.boxd.sh/llms-full.txt
