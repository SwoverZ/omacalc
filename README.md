# Omacalc

A dead-simple calculator built with Qt Quick and C++ that automatically follows the Omarchy theme and system dark/light mode. It appears in the Omarchy menu as **Calculator**.

<img width="800" alt="Omacalc with the Tokyo Night theme" src="screenshots/omacalc.png" />


## Install

Install via the Omarchy Package Repository via the `omacalc` package.

## Usage

The keypad covers the basics: the four arithmetic operators with the usual
precedence (`×` and `÷` before `+` and `−`), decimals, percent, sign toggle,
and backspace. The expression builds up above the display and stays visible
with the result after `=`, so `42 × 3 + 7` reads back exactly as it was entered.
From the keyboard, `^` raises to a power ahead of everything else, so
`2 × 3 ^ 2` gives `18`.

Numbers are grouped with thousands separators as you type, in the display and
the expression line alike, so `1234567.89` reads as `1,234,567.89`. The
fraction is left ungrouped.

Percent follows the familiar calculator convention: with a pending `+` or `−`
it takes that percentage of the running total (`200 + 10 % =` gives `220`),
while with `×`, `÷`, or `^` — or on its own — it simply divides by 100.

## Modes

The button at the top right opens a menu with **Basic** and **Scientific**
(exclusive) and a **Convert** option (independent); the active choices are
marked with a check. Scientific mode adds a collapsible panel above the basic
keypad and the window grows downwards to fit; the choice is remembered. It adds parentheses, `sin`/`cos`/`tan` and their
inverses, `ln`, `log`, `e^x`, `√`, `x²`, `x³`, `1/x`, `n!`, `x^y`, and the
constants `π` and `e`.

Functions work like a pocket scientific calculator: they apply at once to the
number on screen, so `9 √` shows `3`. After `)` they apply to the whole group,
and after `=` to the result. A number next to a parenthesis multiplies it, so
`2 (3 + 4)` is `14`, and `=` closes any parentheses still open. The `deg`/`rad`
key switches the angle unit for the trigonometric functions; whole multiples
of 90° come out exact, so `sin 180` is `0` and `tan 90` is an error.

Everything works from the keyboard too:

- `0-9`, `.`, `+`, `-`, `*` or `x`, `/`, `^`, `%`, `(`, and `)` enter digits,
  operators, and parentheses.
  The numpad enters digits whether or not NumLock is on.
- `Enter` or `=` calculates.
- `Up` brings back an earlier expression from this session, newest first.
- `Backspace` deletes the last digit.
- `C` or `Escape` clears.
- `S` toggles the sign.
- `Ctrl+C` or `Super+C` copies the result, without separators.
- `Ctrl+V` or `Super+V` pastes a number, with or without separators.

## History

The clock button at the top left opens the last 25 calculations, newest first.
Clicking one loads its expression back into the calculator. `Up` does the same
from the keyboard. The list survives restarts and can be cleared from the menu.

## Currency conversion

**Convert** adds a second line under the result with its value in another
currency. Click either currency code to pick from the full list with search,
and use the arrows on the left to swap them: `1965.47 MXN / 100 USD` becomes
`100 MXN / 5.09 USD`, carrying the converted amount into the primary slot.

Rates come from [open.er-api.com](https://open.er-api.com) (166 currencies) and
are refreshed once a day, with a copy cached in `QSettings` for offline use.
The API base is always USD and other pairs are cross rates. A small fallback
table covers the first run before any successful download.

Colors follow the current Omarchy theme (`~/.local/state/omarchy/current/theme/colors.toml`)
and re-tint live when the theme changes. Text follows the desktop text size —
`omarchy display text size`, or GNOME's `text-scaling-factor`.

## Requirements

- Qt 6: `qt6-base`, `qt6-declarative`, `qt6-network`
- `xdg-desktop-portal` and a portal backend

The iA Writer Mono font is bundled under the SIL Open Font License 1.1; see
`fonts/OFL.txt`. The font is copyright Information Architects Inc. and based on
IBM Plex, copyright IBM Corp.

## Development

`bin/build` compiles `build/omacalc` with CMake, and `bin/test` builds and runs the tests offscreen. Building needs `cmake`, `make`, and a C++ compiler on top of the Qt packages above. The package itself is built in [omarchy-pkgs](https://github.com/omacom/omarchy-pkgs/tree/master/pkgbuilds/omacalc).
