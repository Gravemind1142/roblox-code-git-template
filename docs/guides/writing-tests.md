# Writing tests

Tests run inside Roblox, locally in a hidden Studio or in the cloud on the Test place. Why
they're built this way is in the [architecture](../architecture.md#6-tests).

> **The included test runner, `tests/TestRunner.luau`, is a placeholder.** Replace it with a
> real framework ([below](#choose-a-test-framework)).

## Run them

```sh
lute tests                    # in a hidden local Studio (Windows or macOS)
lute tests --cloud            # on the Test place: also runs tests/server/
lute tests --filter Greeting  # only tests whose full name contains the text
```

`--cloud` needs `TEST_PLACE` and `TEST_KEY` in `.env` ([setting up places](setting-up-places.md)).
The command exits non-zero if any test fails.

## Where specs go

Specs are `*.spec.luau` files under `tests/unit/`. They require code by its place in the game
(`ReplicatedStorage.Shared...`): the test build loads your code into the same spots as the
real game.

## Build the instances a test needs

Don't rely on anything being in the place. Build what the test needs in its setup (for a tag
binding, a tagged instance with its attributes) and destroy it in its teardown, as
[tests/unit/Instances.spec.luau](../../tests/unit/Instances.spec.luau) does.

## Start what you test

Scripts in the test build don't run on their own. A spec requires the module it tests and
calls it, so keep logic in ModuleScripts and scripts thin.

## Server-only tests

Locally, tests run in Studio's edit mode, which isn't a running game server. Specs that need
one (server-only APIs, or code that expects the game to be running) go in `tests/server/`.
Local runs skip them; `lute tests --cloud` and CI run them.

## Choose a test framework

| Framework | Status |
|---|---|
| [Jest Roblox](https://github.com/Roblox/jest-roblox) (`roblox/jest` on Wally) | **Recommended.** Roblox's own port of Jest, maintained |
| [Jest Lua](https://github.com/jsdotlua/jest-lua) | A community fork of Jest Roblox, also on Wally. Its releases trail Roblox's |
| [TestEZ](https://github.com/Roblox/testez) | Archived by Roblox in September 2024. Avoid it for new projects |

Only `tests/run.luau` knows which runner is used: switch there, and add the framework's
packages to `test.project.json`.
[studio-run's Jest example](https://github.com/Gravemind1142/studio-run/blob/main/examples/jest.luau)
shows how to start Jest from a studio-run script. Jest loads spec files with `loadstring`, so
the Test place then needs `ServerScriptService.LoadStringEnabled` turned on before it's
published.
