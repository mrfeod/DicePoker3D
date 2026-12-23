# Dice Poker 3D

[![Play in browser](https://img.shields.io/badge/%E2%96%B6_Play_in_browser-965126?style=flat-square)](https://mrfeod.github.io/DicePoker3D/)
[![Windows x64](https://img.shields.io/badge/Windows-x64-87552e?logo=data:image/svg%2Bxml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAyMSAyMSI%2BPHBhdGggZmlsbD0id2hpdGUiIGQ9Ik0wIDBoMTB2MTBIMHptMTEgMGgxMHYxMEgxMXpNMCAxMWgxMHYxMEgwem0xMSAwaDEwdjEwSDExeiIvPjwvc3ZnPg%3D%3D&labelColor=36281e&style=flat-square)](https://github.com/mrfeod/DicePoker3D/releases/latest/download/DicePoker3D-windows-x86_64.zip)
[![Linux x64](https://img.shields.io/badge/Linux-x64-87552e?logo=linux&logoColor=white&labelColor=36281e&style=flat-square)](https://github.com/mrfeod/DicePoker3D/releases/latest/download/DicePoker3D-linux-x86_64.zip)
[![macOS ARM64](https://img.shields.io/badge/macOS-ARM64-87552e?logo=apple&logoColor=white&labelColor=36281e&style=flat-square)](https://github.com/mrfeod/DicePoker3D/releases/latest/download/DicePoker3D-macos-arm64.zip)

<img width="854" height="480" alt="Dice Poker 3D gameplay in Classic and HD" src="media/gameplay.webp" />

A friend and I made Dice Poker 3D in 2012 as a university course project. It’s a game of dice poker against the computer. A candle burns on a wooden table, coins fall into a pile, and the result of each roll depends on which faces are showing when the dice come to rest.

This is a Godot port, made for old times’ sake. [The original source code is here](original_src/).

## How the original game worked

We wrote the game in C++ using Code::Blocks and compiled it with GCC. SDL handled the window and input, OpenGL and GLU took care of the 3D graphics, Tokamak handled the physics of the dice and coins, and FreeType rendered the text.

## What changed in the port

The game now runs on Godot 4.5.1, with the game logic written in GDScript. The dice, coins and candle came from the vertex arrays in the original C++ code. The port keeps the original rules, textures and music. Jolt handles the physics now, and invisible rails keep the dice from flying out of view.

There’s also an HD graphics mode. Each die has its own marble pattern, the candle casts moving shadows, and a little wax runs into the gap between the planks. Click the split die or press **G** to switch between the old and new graphics in the middle of a game.
