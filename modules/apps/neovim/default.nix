{ hostVars, pkgs, ... }:

let
  terminal = hostVars.terminal or "kitty";

  # Treesitter parsers with their queries, prebuilt; config/lua/config/treesitter.lua adds the
  # directory to the runtime path.
  treesitterLanguages = pkgs.symlinkJoin {
    name = "nvim-treesitter-languages";
    paths =
      (pkgs.vimPlugins.nvim-treesitter.withPlugins (
        p: with p; [
          bash
          c
          css
          diff
          html
          javascript
          jsdoc
          json
          lua
          luadoc
          markdown
          markdown_inline
          nix
          python
          query
          regex
          rust
          toml
          tsx
          typescript
          vim
          vimdoc
          yaml
        ]
      )).dependencies
      # bases that the javascript, typescript and html queries inherit from
      ++ (with pkgs.vimPlugins.nvim-treesitter.queries; [
        ecma
        jsx
        html_tags
      ]);
  };
in
{
  environment.systemPackages = with pkgs; [
    gcc
    nodejs
    nil
    nixfmt-tree
    ripgrep
    gnumake
    wl-clipboard # clipboard provider for clipboard=unnamedplus
  ];

  home-manager.sharedModules = [
    (_: {
      programs.neovim.enable = true;
      programs.neovim.withRuby = false;
      programs.neovim.withPython3 = false;
      programs.neovim.extraWrapperArgs = [
        "--set"
        "NVIM_TREESITTER_LANGUAGES"
        "${treesitterLanguages}"
      ];
      xdg.configFile."nvim".source = ./config;
      xdg.desktopEntries = {
        "nvim" = {
          name = "Neovim wrapper";
          genericName = "Text Editor";
          comment = "Edit text files";
          exec = "${pkgs.${terminal}}/bin/${terminal} --class \"nvim-wrapper\" -e nvim %F";
          icon = "nvim";
          mimeType = [
            "text/plain"
            "text/x-makefile"
          ];
          categories = [
            "Development"
            "TextEditor"
          ];
          terminal = false;
        };
      };
    })
  ];
}
