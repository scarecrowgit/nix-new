# Relax (github:makepad/relax): a live compiler and JIT runtime for Rust. `relax run`,
# `relax test` and `relax check` run a Cargo package from source with no rustc in the
# loop, so iterating on ashd needs no local cargo build; real binaries still come only
# from the nix build (scarecrowgit/ashd).
#
# Upstream ships no Cargo.lock. The workspace has no crates.io dependencies (all path
# crates), so ./Cargo.lock is just `cargo generate-lockfile --offline` of the pinned
# source; regenerate it after `nix flake update relax-src` if the build complains.
#
# Relax compiles programs against its own std sources (libs/relax/compiler/std) and
# looks for them next to the checkout it was built from. The build tree is gone after
# the build, so the wrapper points RELAX_STD at the same sources in the store (the
# binary embeds their digest; a mismatch would be refused).
{
  lib,
  rustPlatform,
  makeWrapper,
  openssl,
  src,
}:

rustPlatform.buildRustPackage {
  pname = "relax";
  version = "0-unstable";
  inherit src;

  cargoLock.lockFile = ./Cargo.lock;
  postPatch = ''
    cp ${./Cargo.lock} Cargo.lock
  '';

  cargoBuildFlags = [
    "-p"
    "relax-runner"
    "--bin"
    "relax"
  ];

  # Its own test suite is large and runs programs under the JIT; not needed to ship it.
  doCheck = false;

  nativeBuildInputs = [ makeWrapper ];
  # makepad-network (`relax run <git url>`) links libssl/libcrypto directly.
  buildInputs = [ openssl ];

  postInstall = ''
    wrapProgram $out/bin/relax \
      --set-default RELAX_STD ${src}/libs/relax/compiler/std
  '';

  meta = {
    description = "Live compiler and JIT runtime for Rust (run, test and check without rustc)";
    homepage = "https://github.com/makepad/relax";
    license = with lib.licenses; [
      mit
      asl20
    ];
    mainProgram = "relax";
    platforms = [
      "x86_64-linux"
      "aarch64-linux"
    ];
  };
}
