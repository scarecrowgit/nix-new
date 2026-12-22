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
          astro
          awk
          bash
          c
          caddy
          cmake
          comment
          cpp
          css
          csv
          desktop
          diff
          dockerfile
          editorconfig
          fish
          git_config
          git_rebase
          gitattributes
          gitcommit
          gitignore
          glsl
          go
          gomod
          gosum
          gotmpl
          gowork
          graphql
          hcl
          helm
          html
          http
          hyprlang
          ini
          java
          javascript
          jinja
          jinja_inline
          jq
          jsdoc
          json
          json5
          just
          kdl
          kotlin
          latex
          lua
          luadoc
          luap
          make
          markdown
          markdown_inline
          mermaid
          nginx
          nix
          passwd
          php
          printf
          prisma
          promql
          properties
          proto
          python
          query
          regex
          requirements
          ron
          ruby
          rust
          scss
          sql
          ssh_config
          strace
          svelte
          swift
          terraform
          toml
          tsv
          tsx
          typescript
          udev
          vim
          vimdoc
          vue
          xml
          yaml
          zig
          zsh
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
