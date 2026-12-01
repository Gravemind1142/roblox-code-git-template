# Contributing

Thanks for helping improve the template. This file is about changing the template itself; to
start a game from it, see [Using this template](README.md#using-this-template).

## Before you start

For anything bigger than a small fix, open an issue first, so we can agree on the approach
before you spend time on it. The [architecture](docs/architecture.md) explains the design and
the rules it depends on: a change that bends one of those rules needs a good reason.

## Set up

Follow [getting started](docs/guides/getting-started.md#install): Foreman, then
`foreman install` and `lute pkg install --vendor`. Running the tests locally needs Roblox Studio
on Windows or macOS.

## Make the change

- Keep the template small: it's a starting point that projects copy and then own, so every
  file it ships is a file each project has to understand.
- Update the docs in the same pull request as the behaviour they describe.
- Format with `stylua src tests deploy .lute`. CI checks formatting but doesn't fix it.
- Run everything a PR is checked for before you push:

  ```sh
  lute ci
  ```

## Open a pull request

PRs run the `checks` job from `.github/workflows/pr.yml`, the same as `lute ci`, and it must
pass before merging. On PRs from forks, the cloud tests are skipped (GitHub doesn't give fork
PRs the repo's secrets); run `lute tests` locally instead, and a maintainer will check them.

Changes to deploying or releasing (`deploy/`, `.lute/deploy.luau`, `.lute/release-prod.luau`,
the Deploy and Release Prod workflows) can't be checked on a PR, since they publish places. A
maintainer runs the **Template self-test** workflow after merging, which deploys in every setup
against scratch places. Say in the PR what you changed there and how you tried it: the
[scratch places](docs/guides/releasing.md#try-the-deploys-on-scratch-places) guide shows how
to try deploys on places of your own.

## License

By contributing, you agree that your contributions are licensed under the
[MIT License](LICENSE), like the rest of the template.
