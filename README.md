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

## Using this template

1. Click **Use this template** on GitHub to create your game's repo. Secrets and variables
   aren't copied, so nothing can publish until you set them up.
2. Rename the project from `roblox-code-git-template` to your game's name in
   `default.project.json`, `pkg.luau` and this README.
3. Delete what belongs to the template itself: `.github/workflows/selftest.yml`,
   `.github/CODEOWNERS`, `CONTRIBUTING.md` and `SECURITY.md`. `LICENSE` is the template's MIT
   license: the code you keep from the template stays under it, and your own work is yours to
   license as you choose.
4. Follow [getting started](docs/guides/getting-started.md), then
   [setting up places](docs/guides/setting-up-places.md) for the places, API keys and GitHub
   settings.

## Guides

- [Getting started](docs/guides/getting-started.md): install, where things go, the `lute` commands
- [Writing tests](docs/guides/writing-tests.md)
- [Setting up places](docs/guides/setting-up-places.md): places, API keys and GitHub settings for a new project
- [Choosing your stages](docs/guides/choosing-stages.md): the recipes from Code → Prod to Dev → Stable → Prod, and moving between them
- [Releasing](docs/guides/releasing.md): from a pull request to players, and rolling back

## Design

[Architecture](docs/architecture.md): what the template is and why it's built this way.

## Contributing

Improvements to the template are welcome: see [CONTRIBUTING.md](CONTRIBUTING.md). Report
security problems privately, as [SECURITY.md](SECURITY.md) describes.

## License

[MIT](LICENSE).
