# Galaga Z80 for SpecNext

One Z80 that does the work of Galaga's three, for [our Galaga core](https://github.com/StalePixels/Galaga-for-SpecNext) for the ZX Spectrum Next. That core uses only the T80 in `rtl/cpu/`. The rest of this repo is the MiSTer core, unchanged.

This is a changed copy of **[Arcade-Pacman_MiSTer, the Pac-Man core for MiSTer](https://github.com/MiSTer-devel/Arcade-Pacman_MiSTer)**. For the original project, its documentation and its issues, go there.

## What we changed

The branch `specnext` is the original at commit [`6b5ccb0`](https://github.com/MiSTer-devel/Arcade-Pacman_MiSTer/commit/6b5ccb0) with these changes:

- `rtl/cpu/galaga_cpu.vhd` is new. It is the T80, by Daniel Wallner with fixes by MikeJ, with three sets of registers. The three CPUs take turns on the same logic.

[See every changed line](https://github.com/StalePixels/galaga-z80-for-SpecNext/compare/6b5ccb0...specnext). The licences are those of the original.

[`README.txt`](README.txt) is the original project's own.
