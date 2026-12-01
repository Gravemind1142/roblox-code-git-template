# roblox-code-git-template

A Roblox project template where **git owns the code and the place owns the content**:
code is synced into the game from git, while art, level layout and terrain stay in the place.
On top of Roblox's partially managed Rojo setup it adds tests that run inside Roblox, CI, a
synced Dev place, and deploys to Stable and Prod.

```sh
foreman install
lute pkg install --vendor
rojo serve      # then Connect from the Rojo plugin in your place
lute tests      # run the tests in a hidden Studio
```

## Guides

- [Getting started](docs/guides/getting-started.md): install, where things go, the `lute` commands
- [Writing tests](docs/guides/writing-tests.md)
- [Setting up places](docs/guides/setting-up-places.md): places, API keys and GitHub settings for a new project
- [Choosing your stages](docs/guides/choosing-stages.md): the recipes from Code → Prod to Dev → Stable → Prod, and moving between them
- [Releasing](docs/guides/releasing.md): from a pull request to players, and rolling back

## Design

[Architecture](docs/architecture.md): what the template is and why it's built this way.
