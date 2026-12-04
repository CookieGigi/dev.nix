_: {
  globals.mapleader = " ";
  globals.maplocalleader = " ";

  opts = {
    number = true;
    relativenumber = true;
    expandtab = true; # Insert spaces when pressing Tab
    tabstop = 2; # Display width of a tab character
    shiftwidth = 2; # Width used by indentation commands
    softtabstop = 2;
    # Suppress the swapfile ATTENTION prompt so LSP workspace edits (e.g.
    # cross-file rename) can load files asynchronously without E325.
    shortmess = "filnxtToOFAIc";
  };
}
