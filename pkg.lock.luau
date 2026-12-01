return {
  version = 5,
  dependencies = {
    batteries = "batteries@v1.0.1-nightly.20261120",
    rbxmApply = "rbxmApply@v0.2.0",
  },
  packages = {
    ["batteries@v1.0.1-nightly.20261120"] = {
      installPath = "@pkg/lute--github-6e87d56ef86974ca90629c5ef7ab70e40b102f8210ee178dc95916f940d6854e@ea9aaa9357318670f6ffd18c1af8e87308b5b4cd4137606b66b2bbf1d9f4fa0e/batteries",
      name = "batteries",
      rev = "v1.0.1-nightly.20261120",
      source = "https://github.com/luau-lang/lute",
      sourceKind = "github",
      target = "batteries",
      dependencies = {},
    },
    ["rbxmApply@v0.2.0"] = {
      installPath = "@pkg/rbxm-delivery--github-6cd85d53b94eb646ff8bd5e08046bf3f2491d1200c7979ca649e5f73364d9e86@9fbe06d0103176b8a075ad1f2be9c8b041485afdbe442ba33d16a01769892b04/pull/src/Apply",
      name = "rbxmApply",
      rev = "v0.2.0",
      source = "https://github.com/Gravemind1142/rbxm-delivery",
      sourceKind = "github",
      target = "pull",
      dependencies = {},
    },
  },
}
