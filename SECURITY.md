# Security

## Reporting a vulnerability

Please don't open a public issue for a security problem. Report it privately through
[GitHub's private vulnerability reporting](https://github.com/Gravemind1142/roblox-code-git-template/security/advisories/new)
instead, with what's affected and how to reproduce it. You'll get a reply as soon as possible.

Examples: a way for a pull request to reach the deploy keys, for code from outside `main` to
reach Stable or Prod, or for the managed-code checks (`rbxm-publish verify`, the patch's
allowed refs) to be bypassed.

## Your own project

If you leaked an API key from a project made from this template, revoke it on the Creator
Dashboard (Open Cloud → API Keys) first, then make a new one with the scopes from
[setting up places](docs/guides/setting-up-places.md#2-create-the-api-keys).
