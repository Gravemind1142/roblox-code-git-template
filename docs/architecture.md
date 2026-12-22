# Architecture

What this template is and why it's built this way. How to use it is in the
[guides](guides/).

## 1. Overview

The template follows Roblox's
[partially managed Rojo](https://create.roblox.com/docs/projects/rojo/partially-managed)
workflow: **git owns the code, the place owns the content.** Art lives in packages, and level
layout, lighting and terrain live in the Dev place. The baseline stops at syncing code into
Studio. This template adds tests, CI, keeping Dev's code current, and deploys to Stable and
Prod.

## 2. Places and universes

| Place | Role | Changed by |
|---|---|---|
| User | Your own copy of Dev (or of Prod, before there's a Dev) to work in, such as the local file `lute clone-dev` downloads | You: Rojo + Studio |
| Dev | Where the game comes together | Code: rbxm-pull, from `main` (§4). Art and layout: Team Create |
| Asset | Package originals | Artists: edit, then Publish to Package |
| Stable | The candidate players can try | The deploy job only (§7.2) |
| Prod | The live game | The release job only, with approval (§7.3), or the deploy job until there's a Stable (§7.4) |
| Test | An empty place the cloud tests run in | Nobody, once published (§6) |

Dev (with Asset), Stable, Prod and Test each live in their **own universe**, because several
things are set per universe:

- **Team Create.** Dev needs it on. Stable and Prod need it off, so no live session can hold
  unsaved work that a deploy overwrites.
- **Data and access.** DataStores, MemoryStores, messaging, badges, products, passes and
  collaborator permissions. Stable playtests never touch players' data, and people can get
  access to Dev or Stable without Prod.
- **API key scopes.** A key's write scopes cover only the universes chosen for it, so a key
  for one place can't change another (§8).

The cost: badges, products and passes exist once per universe, with different IDs. Code
looks them up in a config module keyed by `game.GameId`.

A new project doesn't start with every place: it starts with Prod alone (and Test), and adds
Dev and Stable as it needs them (§7.4).

## 3. Principles

1. **Code changes go through git.** Code reaches Dev, Stable and Prod only from `main`.
2. **Every check is machine-checkable.** A change is done when CI passes.
3. **Only CI holds keys that can change Stable or Prod**, as protected environment secrets.
4. **Tags are the interface between code and content** (§5), so either can land first.

## 4. Managed code

Code lives in three **managed containers**, one Rojo folder each: `src/shared`
(`ReplicatedStorage.Shared`), `src/client` (`ReplicatedStorage.Client`, scripts with
`RunContext = Client`) and `src/server` (`ServerScriptService.Server`). How code is organised
inside them is up to the project.

A container is replaced **whole** every time code reaches a place, so nothing outside the
containers is ever touched, and nothing inside them survives a sync. Each service also has a
`Content` folder that Rojo ignores, for the place's own content.

How code reaches each place:

| Place | How | When |
|---|---|---|
| User | `rojo serve` | Live, while you work |
| Dev | [rbxm-pull](https://github.com/Gravemind1142/rbxm-delivery), a Studio plugin, applies the `dev-latest` build inside Team Create, so every collaborator gets it | Someone presses **Sync now** after merges |
| Stable | The deploy's patch applies the same build format to a copy of Dev (§7.2) | Each deploy |
| Prod | A byte-for-byte copy of a Stable version (§7.3) | Each release |

Dev is synced from inside Team Create because a place can't be saved from outside while a
Team Create session is active. Stable doesn't take its code from Dev: it's built from the
commit being deployed, so Dev lagging `main` doesn't matter to a deploy.

Every build also carries a generated `BuildInfo` module (`ReplicatedStorage.Shared.BuildInfo`)
with the commit and ref it was built from.

## 5. The code ↔ level contract

- Any behaviour the level needs (a spawn point, door, pickup, trigger volume or reused prop) is
  a **CollectionService tag on an instance**, configured by **attributes**. There are **no
  scripts in `Content` or inside packages**: a package is configured by tags and attributes on
  its root.
- Code binds to tags in a way that copes with instances being added, removed or streamed out,
  and with **a tag having no instances at all**. So a code change can merge before the
  content it needs exists, and content can be placed before the code that uses it.
- The project keeps **one tag registry in git**: which tags exist, what they go on, and which
  attributes they take.
- Tests build the tagged instances they need (§6), so tag bindings are tested without Dev.
- `Content` never references managed code (ObjectValues and similar): containers are replaced
  whole, so the reference would break on every sync.

How the registry is shaped, how the rules are enforced, and how a project asks for and tracks
content are up to the project.

## 6. Tests

All tests run **inside Roblox**, with [studio-run](https://github.com/Gravemind1142/studio-run):
one entry script (`tests/run.luau`), one build of the code and tests (`test.project.json`),
and two hosts.

- **Local:** a hidden Studio in edit mode, on Windows or macOS. No key.
- **Cloud:** a Luau Execution task on the Test place, on any OS (CI uses this).

Design decisions:

- **Tests bring everything they need.** The build is passed to the script as an input and
  loaded into an empty place. Specs build the instances they need and clean them up, so a
  test never depends on what's in a place, and there are no fixture files.
- **The Test place never changes.** It's an empty place published once. No run uploads to it
  or saves it, so runs don't interfere with each other and no job needs an upload key.
- **Both hosts behave alike.** The build's scripts are disabled, so specs require and start
  what they test. Specs that need a server (edit mode isn't one) go in `tests/server/` and run
  only in the cloud.
- **The test runner is a placeholder**, to be replaced with a real framework. Only
  `tests/run.luau` knows which runner is used.

A cloud task has a 5-minute limit and a place allows 10 unfinished tasks; split the suite
across tasks if it outgrows that.

## 7. Pipeline

GitHub Actions, with every tool pinned in `foreman.toml`.

### 7.1 Workflows

| Workflow | When | Does |
|---|---|---|
| `pr.yml` | Every PR | Format, lint and type check; build the place and the managed containers; bundle the deploy patch; run the tests in the cloud |
| `main.yml` | Merge to `main` | The PR checks again, then publishes the managed containers to the rolling `dev-latest` release, which rbxm-pull reads |
| `deploy.yml` | By hand (a schedule is ready to turn on) | Copies Dev to Stable and patches in the code from one `main` commit (§7.2), or deploys straight to Prod until there's a Stable (§7.4) |
| `release-prod.yml` | By hand, with approval | Copies a Stable version to Prod as is (§7.3); refuses until there's a Stable |

Only `main.yml` writes `dev-latest`, and branch protection on `main` is what makes it
trustworthy.

### 7.2 Stable deploy

One `lute deploy` run (the workflow runs the same command), which runs `place-stage promote
deploy/deploy.toml`:

1. **Copy Dev to Stable** as an unpublished version: Dev's latest *saved* version, byte for
   byte, so everything the place holds (terrain, service settings, teams) comes along without
   depending on what can be serialized.
2. **Patch it** in one Luau Execution task on Stable. Our script, `deploy/patch.luau`, checks
   the build's ref is allowed, applies the build with rbxm-delivery's Apply module (the same
   code rbxm-pull uses), removes every `PackageLink`, and checks its own result.
3. **Save, which publishes.** place-stage saves only if the patch returns `ok`, and a task's
   save always publishes, so the patch's own checks are the last gate before players. A failed
   patch leaves only an unpublished copy.

Why it's shaped this way:

- **The patch runs on Stable, not Dev**, because Dev can't be saved from outside during Team
  Create, and Stable has Team Create off.
- **The build is verified before anything is uploaded** (`rbxm-publish verify`: schema, size,
  SHA-256 and ref), and the task gets those same files, so it applies exactly the build that
  was checked.
- **Only `refs/heads/main` ships.** The allowed refs are an argument in the reviewed config,
  not a default in the script, and the patch refuses to run without them.
- **Package links are stripped in the engine**, so the runner needs no place-file tooling: it
  only moves bytes.

Each deploy is recorded as a `stable-v<N>` GitHub release holding `deploy.json` (the stage,
place and version it published, the Dev version it copied, and the commit applied),
place-stage's full report, and the `build.json` it applied.

### 7.3 Prod release

`place-stage promote deploy/prod.toml` copies **the exact Stable version** a `stable-v<N>`
release recorded to Prod, and publishes it as is: Prod gets the bytes that were tested on
Stable. The job needs approval in a protected environment, checks the release's `deploy.json`
is a published deploy of this project's Stable place, and attaches its own report to
that release.

Rolling back is the same release run with an older `stable-v<N>`, or `place-stage rollback`
to re-publish an earlier Prod version.

### 7.4 Starting with fewer stages

A new project starts as **Code → Prod**: no Dev and no Stable, and each deploy patches the code
into Prod. It adds Dev and Stable later ([choosing your stages](guides/choosing-stages.md) names
the four recipes, from Code → Prod to Dev → Stable → Prod). Two settings choose the shape:

- **`DEPLOY_TO`** (`prod` by default, or `stable`) names the stage the deploy publishes. To
  Prod, the deploy runs in the `prod` environment, so it waits for the same approval as a
  release and uses `PROD_KEY`, and Release Prod refuses to run, since there's no Stable version
  to copy.
- **Without `DEV_PLACE`**, a deploy is **code only**: instead of copying Dev, it patches the
  target's own latest version with the same script and allowed refs (`place-stage exec --save`,
  after reading the latest version number with a snapshot). Everything but the managed
  containers stays as it was in the target.

Why it's shaped this way:

- **The default is the smallest setup.** A new project sets up one place and one deploy key,
  and an unset `DEPLOY_TO` deploys to the only place it has. Adding Stable is an explicit
  switch (`DEPLOY_TO=stable`): until it's made, deploys keep going to Prod, through Prod's
  approval, as they did before.
- **A stage is chosen by a variable, not a renamed one.** Pointing `STABLE_PLACE` at Prod
  would also work, but it would put a key that can publish Prod in an environment without
  Prod's approval, and keep it there after Stable is added.
- **Releases are tagged by the stage they published** (`stable-v<N>`, `prod-v<N>`). `N` is the
  stage's place version, so a Stable place added later, which starts at a low version, can't
  collide with the tags made while deploying to Prod.
- **Release Prod reads the deploy's own record** (`deploy.json`), not place-stage's report,
  whose shape differs between a promote and a code-only exec.

## 8. Places, keys and settings

- **Place IDs are settings, not code.** The deploy configs read `${DEV_PLACE}`,
  `${STABLE_PLACE}` and `${PROD_PLACE}` (or `${TARGET_PLACE}`, which `lute deploy` sets to the
  stage's place) from the environment (repo variables in CI, `.env`
  locally). What a deploy does stays in the reviewed config; only its targets come from
  outside, and each report records which places a run used. The IDs aren't secrets: they're
  in every Roblox URL.
- **One API key per job, with the smallest scope** (`TEST_KEY`, `STABLE_KEY`, `PROD_KEY`).
  Write scopes only cover the universes chosen for a key, so a leaked test or Stable key can't
  publish Prod, and the Prod key is only usable after approval. When deploys go straight to
  Prod (§7.4), `PROD_KEY` takes the deploy's scopes, and is cut back when Stable is added.
  `legacy-asset:manage` can't be limited to universes: it downloads every place the key's owner
  can see, so keys belong to an account or group role that only sees this game.
- **No place files in releases.** Nothing in the pipeline needs one, and a place file is the
  whole game, readable by anyone who can read the repo. A project that wants snapshots can add
  them with place-stage, and should then keep its repo private.

A place over about 100 MiB can't be uploaded through Open Cloud, so a Dev that size can't be
deployed.

## 9. Working rules

The rules the design depends on:

- **Never edit a managed container in Studio.** The next sync replaces it.
- **Art is packages**, edited only in the Asset place. Never edit a package copy in Dev, and
  never move or delete a `PackageLink`. New packages belong to the group, with `AutoUpdate` on.
- **Save Dev explicitly** (File → Save to Roblox) before asking for a deploy: a deploy copies
  Dev's latest *saved* version, and autosave lags by minutes. Run **Update All** on packages
  first, so the copy carries their latest versions.
- **Never put art in a managed container**, and never edit generated files.

## 10. Tools built separately

The general-purpose pieces are their own tools, pinned in `foreman.toml` like the rest:

- [studio-run](https://github.com/Gravemind1142/studio-run) runs a Luau script in a hidden
  Studio or a Luau Execution task, with the same output and exit codes.
- [rbxm-delivery](https://github.com/Gravemind1142/rbxm-delivery): `rbxm-publish` builds and
  publishes the managed containers, `rbxm-pull` applies them in Studio, and the `rbxm-apply`
  Lute package is the same Apply code for the Stable patch (`pkg.luau`).
- [place-stage](https://github.com/Gravemind1142/place-stage) downloads, uploads, patches and
  publishes place versions, with version guards and a JSON report.
