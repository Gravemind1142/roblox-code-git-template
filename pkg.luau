-- Lute packages (docs/architecture.md §7.2). `lute pkg install --vendor` fetches the versions
-- pinned in pkg.lock.luau into .lpm/, which git ignores: run it after cloning or pulling a
-- change to this file, as CI does before every job that uses them.
--
-- rbxm-apply is rbxm-delivery's Apply module, which deploy/patch.luau uses to apply the
-- build. Keep `rev` on the same release as rbxm-publish in foreman.toml, so the build and
-- the code that applies it always come from one release.
--
-- batteries is Lute's own library; the `lute` commands in .lute/ use its cli module to parse
-- their arguments. Keep `rev` on the same tag as lute in foreman.toml.
return {
	package = {
		name = "roblox-code-git-template",
		version = "0.0.0",
		dependencies = {
			batteries = {
				sourceKind = "github",
				name = "batteries",
				source = "https://github.com/luau-lang/lute",
				rev = "v1.0.1-nightly.20261120",
				target = "batteries",
			},
			rbxmApply = {
				sourceKind = "github",
				source = "https://github.com/Gravemind1142/rbxm-delivery",
				rev = "v0.2.0",
				target = "pull",
			},
		},
	},
}
