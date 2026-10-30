_: {
  keymaps = [
    # TAB
    {
      key = "gt";
      mode = "n";
      options.desc = "next tab";
      action = "<cmd>tabnext<CR>";
    }
    {
      key = "gT";
      mode = "n";
      options.desc = "previous tab";
      action = "<cmd>tabprevious<CR>";
    }
    {
      key = "<leader>nt";
      mode = "n";
      options.desc = "Tab";
      action = "<cmd>tabnew<CR>";
    }
    {
      key = "<leader>xt";
      mode = "n";
      options.desc = "Close tab";
      action = "<cmd>tabclose<CR>";
    }

    # Window navigation
    {
      key = "<C-h>";
      mode = "n";
      options.desc = "Focus left window";
      action = "<C-w>h";
    }
    {
      key = "<C-j>";
      mode = "n";
      options.desc = "Focus lower window";
      action = "<C-w>j";
    }
    {
      key = "<C-k>";
      mode = "n";
      options.desc = "Focus upper window";
      action = "<C-w>k";
    }
    {
      key = "<C-l>";
      mode = "n";
      options.desc = "Focus right window";
      action = "<C-w>l";
    }

    # Buffer navigation
    {
      key = "<C-p>";
      mode = "n";
      options.desc = "Previous file";
      action = "<cmd>bprevious<CR>";
    }
    {
      key = "<C-n>";
      mode = "n";
      options.desc = "Next file";
      action = "<cmd>bnext<CR>";
    }

    # Comments
    {
      key = "<leader>cc";
      mode = ["n" "v"];
      options.desc = "toggle comments";
      action = "<cmd>normal gcc<CR>";
    }
  ];
}
