# Startup tuning. Neither knob is a large win at this config size -- startup is
# already ~80ms -- but both are free once configured, and combinePlugins is the
# setting that stops degrading as plugins are added.
_: {
  # Byte-compiles the generated `init.lua` (LuaJIT bytecode, not source) and the
  # lua files shipped in `extraFiles`. `plugins`, `luaLib` and `nvimRuntime` stay
  # off: those cover third-party and nvim runtime code we do not own, and
  # compiling them moves the cost to build time for no measurable runtime gain.
  performance.byteCompileLua = {
    enable = true;
    initLua = true;
    configs = true;
  };

  # EXPERIMENTAL upstream: merges the plugin directories into one so nvim walks
  # a single `pack/*/start/` entry instead of 15. Every combined plugin must have
  # unique relative paths or `buildEnv` fails the build -- these two do not:
  #
  #   snacks.nvim   queries/lua/highlights.scm == nvim-treesitter-grammars'
  #   conform.nvim  doc/recipes.md             == blink.cmp's
  #
  # `doc/tags` is deliberately absent from that list: `mk-plugin-pack.nix` runs
  # `rm -vf doc/tags` on each plugin and `fixupPhase` regenerates a single tags
  # file for the merged pack, so every plugin keeps its own `:help` topics.
  #
  # Note `config.build.extraFiles` is always force-added to `standalonePlugins`
  # by nixvim (`modules/top-level/files/default.nix:150`), which is why our
  # `queries/nix/injections.scm` does not collide with nvim-treesitter-grammars.
  performance.combinePlugins = {
    enable = true;
    standalonePlugins = [
      "snacks.nvim"
      "conform.nvim"
    ];
  };
}
