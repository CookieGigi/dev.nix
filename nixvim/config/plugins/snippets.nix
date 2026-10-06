# `mini.snippets` is the engine behind the `snippets` source in
# `completion.nix`; the preset there points blink at this module. Snippet
# bodies are language specific and live in `languages/<lang>.nix`.
_: {
  plugins.mini-snippets.enable = true;
}
