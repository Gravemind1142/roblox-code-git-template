# Setting up places

One-time setup for a new project: the places, the API keys and the GitHub settings. Why it's
split this way is in the [architecture](../architecture.md#2-places-and-universes).

A new project starts as **Code → Prod**: one live place, and each deploy patches the code from
`main` into it. Add [Dev](#add-dev) when artists and level designers join, and
[Stable](#add-stable) when you have playtesters ([choosing your stages](choosing-stages.md)
compares the recipes).

## 1. Create the places

Create each as its own experience (universe), owned by your group:

| Place | Team Create | Start with |
|---|---|---|
| Prod | Off | Your starting level, published once. Deploys replace only the code; nobody edits it in Studio after that |
| Test | Off | An empty Baseplate, published once. Never touch it again |

Note each place as `<universeId>/<placeId>`. Both IDs are in the place's URLs on the Creator
Dashboard.

## 2. Create the API keys

On the Creator Dashboard, under Open Cloud → API Keys. Own the keys from an account (or group
role) that can only see this game's experiences: `legacy-asset:manage` can download every
place its owner can see.

| Key | Scopes | Experiences |
|---|---|---|
| `TEST_KEY` | `luau-execution-sessions:read`, `luau-execution-sessions:write` | Test |
| `PROD_KEY` | `legacy-asset:manage`; `luau-execution-sessions:write` | Prod |

`luau-execution-sessions:write` can publish a place (a task's save publishes), so treat it as
a publish permission. Keys used from GitHub-hosted runners need `0.0.0.0/0` as an accepted IP.

## 3. Configure the GitHub repo

**Variables** (Settings → Secrets and variables → Actions → Variables):

- `TEST_PLACE`, `PROD_PLACE`, each `<universeId>/<placeId>`

**Secrets and environments:**

- Repository secret `TEST_KEY`.
- Environment `prod`, with secret `PROD_KEY` and **required reviewers**: whoever approves
  deploys to players. A solo prototype can leave reviewers off until someone else can merge.

**Branch protection on `main`:** pull requests only, with the `checks` job (from the `PR`
workflow) required to pass. Only `main` ships, so this is what guards what players get.

Until `TEST_PLACE` and `TEST_KEY` are set, PRs skip the cloud tests with a warning.

## 4. Your local `.env`

`.env` uses the same names as the GitHub settings, for the `lute` commands that talk to
Roblox. Fill in `TEST_PLACE` and `TEST_KEY` to run `lute tests --cloud`.

The deploy settings (`DEPLOY_TO`, `DEV_PLACE`, `STABLE_PLACE`, `STABLE_KEY`, `PROD_PLACE`,
`PROD_KEY`) are for trying deploys locally. Point them at **scratch places** with their own
keys, never the real ones: the real deploy keys belong to CI only
([releasing](releasing.md#try-the-deploys-on-scratch-places)). The exception is `DEV_PLACE`: the
commands only ever read it, so it can be the real Dev, as `lute clone-dev` needs
([add Dev](#add-dev)).

## Check it works

```sh
lute tests --cloud
```

Then open a PR: its checks should all pass, including the cloud tests. After merging, run
Actions → **Deploy** to publish the code to Prod ([releasing](releasing.md)).

## Add Dev

For **Dev → Prod**: artists and level designers work in Dev, and each deploy takes Dev's
content along with the code.

1. **Create Dev** (Team Create **on**) as its own experience, starting from a copy of Prod (open
   Prod in Studio and publish it to the new experience): from now on, every deploy replaces the
   deployed place's content with Dev's. Put the place's own content in the `Content` folders,
   and art as packages.
2. **Create Asset** in Dev's universe, for package originals.
3. **Variable** `DEV_PLACE`, and add `universe-places:write` to the deploying key (`PROD_KEY`,
   or `STABLE_KEY` once you have Stable).
4. **Install rbxm-pull**, so Dev's own code stays current between deploys (deploys don't need
   it). Everyone who syncs Dev installs the
   [rbxm-pull](https://github.com/Gravemind1142/rbxm-delivery) Studio plugin (`RbxmPull.rbxm`,
   from an rbxm-delivery release). Then, in Dev, open it from the toolbar and set, under
   **Settings**, once:

   - the repository: this repo
   - the channel: `dev-latest`
   - the allowed ref: `refs/heads/main`

   These are stored on a `ServerStorage.RbxmPull` marker in Dev, so every collaborator syncs
   from the same source. If the repo is private, each person also gives the plugin their own
   read-only, fine-grained GitHub token (kept in their plugin settings, never in the place).
   rbxm-delivery's README has the details.
5. **Let developers clone Dev** (optional), to test their code against it before merging
   ([getting started](getting-started.md#test-against-dev-before-merging)). Each developer puts
   `DEV_PLACE` in their `.env`, and a `DEV_KEY` of their own with only `legacy-asset:manage`.
   That key can't change any place, but it can download every place its owner can see, so own it
   from an account that only sees this game ([API keys](#2-create-the-api-keys)). It isn't a
   GitHub secret: CI doesn't use it.

From then on, run **Update All** on packages in Dev and **Save** it before each deploy
([releasing](releasing.md#3-deploy)).

## Add Stable

For **Dev → Stable → Prod** (or Code → Stable → Prod without Dev): each deploy goes to Stable
for playtesters first, and Release Prod copies a tested Stable version to Prod.

1. **Create Stable** (Team Create off) as its own experience, published once. Without Dev,
   start it from a copy of Prod: code-only deploys keep its content.
2. **Key** `STABLE_KEY` on Stable, with the deploy scopes: `legacy-asset:manage`;
   `luau-execution-sessions:write`, plus `universe-places:write` if you have Dev.
3. **Variables** `STABLE_PLACE`, and `DEPLOY_TO` = `stable`.
4. **Environment** `stable`, with secret `STABLE_KEY`.
5. **Cut `PROD_KEY` back** to the release scopes, since it no longer patches:
   `legacy-asset:manage`; `universe-places:write`.

Earlier `prod-v<N>` releases stay as the record of the direct deploys; new deploys are
`stable-v<N>`, released with **Release Prod** ([releasing](releasing.md#4-release-to-prod)).
