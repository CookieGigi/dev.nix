_: {
  plugins.lualine = {
    enable = true;
    settings = {
      # Catppuccin ships a lualine theme per flavour and reads
      # `transparent_background` from colorscheme.nix, so `auto` keeps the
      # statusline in sync with the colorscheme instead of hardcoding colors.
      options.theme = "auto";
      sections = {
        lualine_a = ["mode"];
        lualine_b = ["branch"];
        lualine_c = [
          {
            __unkeyed-1 = "filename";
            path = 1;
            symbols = {
              modified = " [+]";
              readonly = " [RO]";
            };
          }
        ];
        lualine_x = [
          "diagnostics"
          # `lsp_status` is the component name; `lsp` resolves to nothing and
          # would silently render as a blank.
          "lsp_status"
          "encoding"
          "fileformat"
          "filetype"
        ];
        lualine_y = ["progress"];
        lualine_z = ["location"];
      };
    };
  };
}
