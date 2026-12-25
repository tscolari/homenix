{
  lib,
  config,
  ...
}:

with lib;

let

  enabled = (config.programs.homenix.enable && config.programs.homenix.nvim.enable);

in
{
  config = mkIf enabled {
    programs.nixvim = {
      plugins.blink-cmp.settings = {
        keymap = {
          # <C-y> accept, <C-n>/<C-p>/<Up>/<Down> select, <C-e> cancel,
          # <C-space> show/toggle docs, <C-b>/<C-f> scroll docs, <Tab>/<S-Tab> snippets.
          preset = "default";

          # Snippet jumps stay on <C-j>/<C-k>. This replaces the preset's <C-k>
          # signature toggle; the signature window already opens while typing.
          "<C-j>" = [
            "snippet_forward"
            "fallback"
          ];
          "<C-k>" = [
            "snippet_backward"
            "fallback"
          ];
        };

        # Snippets expand through vim.snippet; friendly-snippets is picked up
        # from the runtimepath.
        snippets.preset = "default";

        sources.default = [
          "lsp"
          "path"
          "snippets"
          "buffer"
        ];

        completion = {
          # Highlight the first (best-ranked) entry without inserting it until
          # it is accepted.
          list.selection = {
            preselect = true;
            auto_insert = false;
          };

          menu.border = "rounded";

          documentation = {
            auto_show = true;
            window.border = "rounded";
          };
        };

        signature = {
          enabled = true;
          window = {
            border = "rounded";
            show_documentation = true;
          };
        };

        # Keep the command line on Neovim's native completion.
        cmdline.enabled = false;
      };
    };
  };
}
