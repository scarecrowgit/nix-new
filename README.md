# nixos-setup

The NixOS configuration of two machines, one flake:

| Host | Machine |
| --- | --- |
| `abyss` | the desktop: 16 threads, AMD GPU, Secure Boot via lanzaboote |
| `surface` | Surface Laptop 4: linux-surface kernel, LUKS + btrfs, face unlock ([its README](hosts/surface/README.md)) |

The desktop they run is **ashd**, a Rust/GPUI shell on a fork of niri. It lives in its own
repository, [scarecrowgit/ashd](https://github.com/scarecrowgit/ashd), with its NixOS module,
its docs and its screenshots; here it is the input `ashd`, switched on and tuned by the `ashd.*`
options in `hosts/*/desktop.nix`.

(Until 2026-12-31 this repository was called nix-new, held the shell as well, and `abyss` was
`Ivant-main`.)

## Layout

```text
flake.nix  flake.lock
hosts/abyss/          the desktop: default, boot, storage, disk-layout, hardware-configuration,
                      vars (plain data), packages, desktop (sets the ashd.* options)
hosts/surface/        the laptop: the same, plus kernel, power, face, touch, installer
modules/base/         shared system settings: nix, locale, boot, fonts, zsh, starship,
                      tmux, gh, docker/, openvpn/
modules/apps/         kitty, yazi, flclashx, claude-desktop, antigravity, browsers, meetrec,
                      fastfetch/, neovim/
packages/             programs that nixpkgs lacks (`nix build .#<name>`)
overlays/discord.nix  Discord newer than the pinned nixpkgs has
tests/                greeter-pam.nix (who gets in at the login screen), disk layout checks
```

Every directory in `hosts/` is a host. A new one: copy `hosts/abyss`, replace
`hardware-configuration.nix` (`ashd sys generate-hardware-config <host>` writes it) and edit
`vars.nix`.

## Check, build, switch, roll back

```sh
nix flake check --no-build                         # evaluates everything
nix build .#checks.x86_64-linux.ashd-setup         # the shell's tests that read this repository
nix build .#checks.x86_64-linux.greeter-pam        # VM test: who gets in at the login screen

rebuild                                            # zsh alias: build and activate this machine
nixos-rebuild test --flake .#<host>                # try a branch; the next boot undoes it
sudo nixos-rebuild switch --rollback               # back to the previous generation
nixos-rebuild list-generations                     # or pick one in the boot menu
```

On `surface`, `rebuild` builds on `abyss` and copies the result back.

## The desktop, from here

```sh
nix flake update ashd                              # take what was merged in scarecrowgit/ashd
nixos-rebuild test --flake .#<host> --override-input ashd path:/path/to/ashd   # try a checkout
```

The niri fork, File Manager and Activity Monitor are inputs of ashd, so they come with it: bump
them there. The generated niri config can be checked without a session:

```sh
nix eval --raw '.#nixosConfigurations.abyss.config.environment.etc."niri/config.kdl".text' > /tmp/config.kdl
niri validate -c /tmp/config.kdl
```
