# Releasing

How a change gets from a pull request to players. What each step does and why is in the
[architecture](../architecture.md#7-pipeline). This guide assumes the
[setup](setting-up-places.md) is done. Which steps you have depends on your
[recipe](choosing-stages.md):

```
Code → Prod:          PR → merge → Deploy → Prod
Dev → Stable → Prod:  PR → merge → Sync Dev → Deploy → Stable → Release Prod → Prod
```

## 1. Merge to main

*With Dev*, you can try a branch against a local copy of Dev first, with `lute clone-dev`
([getting started](getting-started.md#test-against-dev-before-merging)).

Every PR runs the `PR` workflow: format, lint and type checks, the builds, and the tests in
the cloud. `lute ci` runs the same checks locally.

On merge, the `Main` workflow runs the checks again and publishes the code to the
`dev-latest` release.

## 2. Sync Dev

*With Dev.* In Dev, open rbxm-pull and press **Sync now** after merges. It replaces the three
managed containers with the `dev-latest` build, as one undoable step that every collaborator
sees through Team Create.

If rbxm-pull isn't available, someone can sync Dev the baseline way: `rojo serve` from an
up-to-date `main`, and Connect.

## 3. Deploy

*With Dev*, before deploying, in Dev:

1. Run **Update All** on packages.
2. **Save** (File → Save to Roblox).

Then, in GitHub: Actions → **Deploy** → Run workflow. Leave the commit empty to deploy the
latest `main` commit whose `Main` run passed, or give a commit on `main`.

It deploys to Prod, through the `prod` environment's approval, or to Stable once you've
[added it](setting-up-places.md#add-stable) (`DEPLOY_TO=stable`). A successful run publishes
that stage and creates a `prod-v<N>` (or `stable-v<N>`) release, where `N` is the stage's new
version. If it fails, nothing is published, there's nothing to clean up, and the deploy's
report is attached to the workflow run.

To deploy on a schedule, uncomment the `schedule` in `.github/workflows/deploy.yml`.

## 4. Release to Prod

*With Stable.* Check the Stable candidate on live Stable servers. Then: Actions → **Release
Prod** → Run workflow, with the `stable-v<N>` release to ship. A reviewer on the `prod`
environment approves the run.

It publishes exactly that Stable version to Prod, and attaches its report to the
`stable-v<N>` release, so each release shows every time it went to Prod.

## Roll back Prod

*With Stable*, run **Release Prod** again with an older `stable-v<N>`.

To re-publish an earlier *Prod* version as is instead (the way to roll back without Stable),
use `place-stage rollback`. It needs `PROD_KEY`, so run it from a job in the `prod`
environment:

```sh
place-stage rollback <universeId>/<placeId>@<older version> --expect-latest <latest version> --api-key-env PROD_KEY
```

Without Stable you can also run **Deploy** with an older commit. With Dev, that ships Dev's
*current* content with the older code.

## Change the patch script

Every deploy publishes, so try a change to `deploy/patch.luau` before it ships.

Locally, with no key: `lute patch-dryrun` runs the patch in a hidden Studio and never saves.
To run it against a copy of the place you deploy from (Dev, or the target itself without Dev),
download one first, with the deploy key:

```sh
place-stage snapshot <universeId>/<placeId>@latest --out build/source.rbxl --api-key-env PROD_KEY
lute patch-dryrun --place build/source.rbxl
```

`place-stage` reads the key from your shell's environment, not `.env`. Keep the file local:
it's the whole game. Local runs differ from a real task in two ways: Studio's edit mode rather
than a server, and no native code generation, so hashing is slower.

On a real version of the target, in the cloud: `place-stage exec` without `--save` runs the
bundled patch in a task and saves nothing. It needs the deploy key, so run it from a job in
the target's environment.

## Try the deploys on scratch places

To try the deploys without touching the real places, make scratch places, each in its own
experience, for the stages you want to try:

- **Scratch Prod**, and **scratch Stable**: Team Create off.
- **Scratch Dev:** Team Create on. Give it some content and a package, so you can see the
  deploy leave the content alone and strip the package links.

Create scratch keys with the scopes from [setting up places](setting-up-places.md), for the
scratch experiences only. That also checks those scopes are enough before you create the real
keys. Put the places and keys in `.env`, then, from `main` (only `refs/heads/main` ships):

```sh
lute deploy          # with .env's defaults: Code -> Prod; writes build/deploy.json
```

It says which place it will publish, with which code and content, and asks before
publishing. The workflow passes `--force` to skip the question.

`lute deploy` follows the same settings as the workflow, so set `DEV_PLACE` and
`DEPLOY_TO=stable` in `.env` to try the other recipes. With `DEPLOY_TO=stable`:

```sh
lute deploy          # -> Stable, patched and published
lute release-prod    # that Stable version -> Prod, published as is
```

Without an argument, `lute release-prod` releases the Stable version in `build/deploy.json`,
after the same checks as the workflow. Give it a version (`lute release-prod 12`) to release
another one.
