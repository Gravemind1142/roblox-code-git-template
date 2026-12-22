# Getting started

## Install

You need [Foreman](https://github.com/Roblox/foreman), and Roblox Studio on Windows or macOS
for local test runs (signed in at least once). Then, in the repo:

```sh
foreman install
lute pkg install --vendor
```

The first installs every tool at the version pinned in `foreman.toml`. The second fetches the
Lute packages pinned in `pkg.lock.luau` into `.lpm/` (the `lute` commands and the deploy patch
need them).

For anything that talks to Roblox (cloud tests, trying deploys), copy `.env.example` to `.env`
and fill in what you need. [Setting up places](setting-up-places.md) explains each value.

## Work in Studio

Work in your own **User place**: a copy of Dev (or of Prod, before you have a Dev), so you
have the level and art around your code. Then:

```sh
rojo serve
```

and **Connect** from the Rojo plugin. Rojo syncs the three managed containers into the place
as you edit. Play the place to see `Hello world from the server!` and
`Hello world from the client!` in the output.

### Test against Dev before merging

With a Dev place, you can try your branch against Dev's current level and art before it reaches
`main`. Set `DEV_PLACE` and `DEV_KEY` in `.env` ([setting up places](setting-up-places.md#add-dev)),
then:

```sh
lute clone-dev --open
rojo serve
```

The first downloads Dev's latest saved version to `build/dev.rbxl`, if you don't have it
already, and opens it in Studio. **Connect** from the Rojo plugin to replace the copy's code
with yours, and play. Without `--open` it only downloads.

- The copy is a local file: nothing you do in it reaches Dev, unless you publish it there
  yourself.
- Someone has to save Dev for its newest edits to be in the copy: in Team Create, autosave lags
  by minutes.
- If you save changes to the copy, `lute clone-dev` keeps them. Once Dev has a newer version it
  stops instead of replacing the file: move it to keep your changes, or pass `--force` to
  discard them.
- It isn't Dev's experience, so DataStores and anything else tied to the universe don't work as
  they do in Dev.
- Keep it private: it's the whole game. Git ignores it.

Without a key, someone with access to Dev can open it in Studio and use **File → Download a
Copy** instead.

Don't connect Rojo to Dev itself: Dev gets its code from rbxm-pull ([releasing](releasing.md)).

## Where things go

| Path | What |
|---|---|
| `src/shared/` | `ReplicatedStorage.Shared`: code both sides use |
| `src/client/` | `ReplicatedStorage.Client`: client code (`*.client.luau` scripts run there) |
| `src/server/` | `ServerScriptService.Server`: server code |
| `tests/` | Specs and the test entry script ([writing tests](writing-tests.md)) |
| `deploy/` | The deploy patch script and the deploy configs ([releasing](releasing.md)) |
| `.lute/` | The `lute` commands below; add your own checks here |
| `.github/workflows/` | CI ([releasing](releasing.md)) |
| `default.project.json` | The Rojo project; each service also has a `Content` folder Rojo ignores, for the place's own content |
| `rbxm-publish.json` | Which folders are managed containers |
| `test.project.json`, `analysis.project.json` | The test build, and the tree luau-lsp type-checks against |

Organise code inside `src/shared`, `src/client` and `src/server` however you like. To add
another managed container, add it to `rbxm-publish.json` and to all three project files.

The hello world is `src/shared/Greeting.luau` (unit tested), used by
`src/server/Hello.server.luau` and `src/client/Hello.client.luau`. Replace it with your game.

## Commands

Shorthands for common workflows, as Lute scripts in `.lute/`. They run from anywhere in the
repo and read `.env` themselves.

| Command | Does |
|---|---|
| `lute analyze` | Lint and type check: selene, luau-lsp, and `lute check` for `.lute/` |
| `lute build` | Build the place, the managed containers and the bundled deploy patch into `build/` |
| `lute tests [--cloud] [--filter <text>]` | Run the tests ([writing tests](writing-tests.md)) |
| `lute clone-dev [--open] [--force]` | Download Dev's latest saved version to `build/dev.rbxl` if your copy is out of date; `--open` opens it in Studio, `--force` discards changes you saved to it ([testing against Dev](#test-against-dev-before-merging)) |
| `lute ci [--cloud]` | Everything a PR is checked for, stopping at the first failure |
| `lute patch-dryrun [--place <file>]` | Try the deploy patch locally, without saving or a key |
| `lute deploy [--commit <sha>] [--force]` | Deploy the code from `main` to the stage `DEPLOY_TO` names, which publishes it. Says what it will publish and asks first; `--force` skips the question ([releasing](releasing.md)) |
| `lute release-prod [<stable version>]` | Copy a Stable version to Prod and publish it |

Formatting is checked, not fixed, by CI. To fix it: `stylua src tests deploy .lute`.

Run `lute ci` before opening a PR. The first `lute analyze` downloads luau-lsp's Roblox type
definitions into `build/`, at the pinned luau-lsp version.
