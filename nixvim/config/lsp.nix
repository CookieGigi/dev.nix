_: {
  lsp = {
    codelens.enable = true;
    inlayHints.enable = true;
  };

  keymaps = [
    {
      key = "gd";
      mode = "n";
      options.desc = "Definition";
      action = "<cmd>lua vim.lsp.buf.definition()<CR>";
    }
    {
      key = "gD";
      mode = "n";
      options.desc = "Declaration";
      action = "<cmd>lua vim.lsp.buf.declaration()<CR>";
    }
    {
      key = "gi";
      mode = "n";
      options.desc = "Implementations";
      action = "<cmd>lua vim.lsp.buf.implementation()<CR>";
    }
    {
      key = "gI";
      mode = "n";
      options.desc = "Type";
      action = "<cmd>lua vim.lsp.buf.type_definition()<CR>";
    }
    # `gr` was a Vim default mapping and Neovim dropped it in 0.11, so it is
    # free to re-use. It opens the plain location list, where `<leader>fr` opens
    # the picker over the same set -- the two are deliberately different.
    {
      key = "gr";
      mode = "n";
      options.desc = "References (location list)";
      action = "<cmd>lua vim.lsp.buf.references()<CR>";
    }

    {
      key = "<leader>sd";
      mode = "n";
      options.desc = "Documentation";
      action = "<cmd>lua vim.lsp.buf.hover()<CR>";
    }
    {
      key = "<leader>ss";
      mode = "n";
      options.desc = "Signature";
      action = "<cmd>lua vim.lsp.buf.signature_help()<CR>";
    }

    {
      key = "<leader>fr";
      mode = "n";
      options.desc = "References";
      action = "<cmd>lua Snacks.picker.lsp_references()<CR>";
    }

    {
      key = "<leader>cr";
      mode = "n";
      options.desc = "Rename";
      action = "<cmd>lua vim.lsp.buf.rename()<CR>";
    }
  ];
}
