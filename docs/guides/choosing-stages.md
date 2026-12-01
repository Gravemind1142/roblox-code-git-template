# Choosing your stages

The full pipeline is Test, Dev, Stable and Prod ([architecture](../architecture.md#2-places-and-universes)),
but a new project rarely needs all of them. The template starts with the smallest, **Code →
Prod**, and you add each stage when the project needs it: nothing about the code changes, only
settings.

## Recipes

Each recipe is named for the path a change takes to players. Content comes either from Dev
or, with no Dev, from what's already in the place deployed to ("Code").

| Recipe | When | Setup |
|---|---|---|
| **Code → Prod** | Prototyping: no art, no playtesters. **The starting setup** | [Setting up places](setting-up-places.md) |
| **Dev → Prod** | Art and levels, but no playtesters yet | The above, then [add Dev](setting-up-places.md#add-dev) |
| **Code → Stable → Prod** | Playtesters, but no art | The starting setup, then [add Stable](setting-up-places.md#add-stable) |
| **Dev → Stable → Prod** | The full pipeline | The starting setup, then add Dev and Stable |

Add Dev and Stable in either order, whenever the project needs them.

**Code → Prod.** Each deploy patches the code from `main` into Prod's own latest version. The
level is whatever Prod was first published with, and nobody edits Prod in Studio.

**Dev → Prod.** Each deploy copies Dev's latest saved version to Prod and patches the code
in. With no Stable to try a deploy on first, the `prod` environment's required reviewers are
the gate before players.

**Code → Stable → Prod.** Each deploy patches the code into Stable's own latest version, where
playtesters try it. **Release Prod** then copies that exact Stable version to Prod.

**Dev → Stable → Prod.** Each deploy copies Dev to Stable and patches the code in, and Release
Prod copies a tested Stable version to Prod.

## The settings

Two repo variables decide which recipe you're running:

| Setting | What it chooses |
|---|---|
| `DEPLOY_TO` | Where **Deploy** publishes. Unset or `prod` (the default): Prod directly, through the `prod` environment's approval, and Release Prod refuses to run. `stable`: Stable, and **Release Prod** copies a Stable version to Prod |
| `DEV_PLACE` | Unset: **code only**: a deploy patches the code into the target's own latest version, and everything else in it stays as it is. Set: a deploy copies Dev's latest saved version and patches the code in |

| Recipe | `DEPLOY_TO` | `DEV_PLACE` |
|---|---|---|
| Code → Prod | Unset | Unset |
| Dev → Prod | Unset | Set |
| Code → Stable → Prod | `stable` | Unset |
| Dev → Stable → Prod | `stable` | Set |

The stage Deploy targets needs its place variable (`PROD_PLACE` or `STABLE_PLACE`) and its
environment (`prod` or `stable`) with a key that has the deploy scopes on that stage
([setting up places](setting-up-places.md#2-create-the-api-keys)). Each deploy is recorded as a
`<stage>-v<N>` GitHub release (`prod-v12`, `stable-v12`), where `N` is the version it
published.

Tests don't depend on the recipe: until `TEST_PLACE` and `TEST_KEY` are set, PRs skip the
cloud tests with a warning, and `lute tests` still runs them locally, except `tests/server/`.

## Rolling back without Stable

With deploys going straight to Prod there's no Stable version to re-release. Either:

- re-publish an earlier Prod version as is, with `place-stage rollback`
  ([releasing](releasing.md#roll-back-prod)), or
- run **Deploy** with an older commit. With Dev, that ships Dev's *current* content with the
  older code.
