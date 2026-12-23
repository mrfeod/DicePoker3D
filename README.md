# Dice Poker 3D

[![Play in browser](https://img.shields.io/badge/%E2%96%B6_Play_in_browser-965126?style=flat-square)](https://mrfeod.github.io/DicePoker3D/)

<img width="854" height="480" alt="Dice Poker 3D gameplay in Classic and HD" src="media/gameplay.webp" />

A friend and I made Dice Poker 3D in 2012 as a university course project. It’s a game of dice poker against the computer. A candle burns on a wooden table, coins fall into a pile, and the result of each roll depends on which faces are showing when the dice come to rest.

This is a Godot port, made for old times’ sake. [The original source code is here](original_src/).

## How the original game worked

We wrote the game in C++ using Code::Blocks and compiled it with GCC. SDL handled the window and input, OpenGL and GLU took care of the 3D graphics, Tokamak handled the physics of the dice and coins, and FreeType rendered the text.

## What changed in the port

The game now runs on Godot 4.5.1, with the game logic written in GDScript. The dice, coins and candle came from the vertex arrays in the original C++ code. The port keeps the original rules, textures and music. Jolt handles the physics now, and invisible rails keep the dice from flying out of view.

There’s also an HD graphics mode. Each die has its own marble pattern, the candle casts moving shadows, and a little wax runs into the gap between the planks. Click the split die or press **G** to switch between the old and new graphics in the middle of a game.
