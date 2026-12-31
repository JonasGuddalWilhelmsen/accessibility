# GNOME and OpenCode colorway

A low-glare dark colorway for a light-sensitive (LHON) desktop, shared by the
GNOME desktop and the OpenCode terminal UI. It is built from two palettes that
follow the same rules:

- **Calm Teal** — the teal-tinted near-black suite: the `CalmTeal` GTK3 theme,
  the Terminator profile and tab chrome, the Ptyxis palette, and the
  `calm-teal` OpenCode theme.
- **Akko Fakko** — the GTK user CSS currently installed over the base theme:
  ink surfaces, blue selection, yellow focus ring. The palette is defined by
  the Akko Fakko macro tracker app, where `tools/gnome_theme.py` also measures
  its pairs.

## Design rules

- **No pure black or white.** Backgrounds are near-black with a subtle tint
  (`#111718` teal, or `#0f1317` blue-black); text is softened off-white.
- **Luminance first.** Primary text is at least 7:1 (WCAG AAA) on every
  surface it is used on; muted and disabled text stays at least 4.5:1 (AA).
  Contrast comes from brightness, not hue alone.
- **Low-saturation accents.** Pastel steel, sage, sand, rose, mauve, aqua,
  and one dandelion yellow. No bright saturated blocks.
- **Never colour alone.** Error, warning, success, and info are always paired
  with an icon or symbol and a text label.
- **Selection sets both colours.** A selected row always gets its background
  *and* its foreground together, so it can never end up dark text on a dark
  box. The Akko Fakko CSS also gives the selection a 1 px edge so it stays a
  visible shape, and uses a dark fill rather than a light bar across a whole
  row (which glares).

## What is active on the desktop

| Piece | Current setting | File in this repo |
|---|---|---|
| GNOME colour scheme | `prefer-dark` | gsettings |
| GNOME accent | `blue` | gsettings |
| GTK3 base theme | `CalmTeal` | `config/gnome/themes/CalmTeal/` |
| GTK3 user CSS | Akko Fakko | `config/gnome/gtk-3.0/gtk.css` |
| GTK4 / libadwaita user CSS | Akko Fakko | `config/gnome/gtk-4.0/gtk.css` |
| Terminator | Calm Teal palette | `config/gnome/terminator/config` |
| Terminator chrome | Calm Teal tabs and panes | `config/gnome/themes/CalmTeal/gtk-3.0/apps/terminator.css` |
| Ptyxis | Calm Teal palette | `config/gnome/ptyxis/Calm Teal.palette` |
| OpenCode (V2) | `calm-teal`, dark | `opencode/themes/calm-teal.json` |

GTK reads user CSS above the theme, so the Akko Fakko CSS wins for widget
colours in both GTK3 and GTK4 apps. The CalmTeal theme supplies the GTK3 base
and Terminator's own tab, pane, and search-bar chrome. Terminator and Ptyxis
keep the Calm Teal terminal palette.

The installed user CSS files are mirrored to `gtk-dark.css` next to each
`gtk.css`; `install.sh` does the same.

## Renders

GNOME / libadwaita with the Akko Fakko user CSS (ink surfaces, blue selection,
yellow focus ring and primary action):

![A libadwaita window using the Akko Fakko colorway](images/gnome-akko-fakko.png)

The Calm Teal terminal palette (Terminator), with status rows that pair a
symbol and a label with the colour:

![A terminal using the Calm Teal ANSI palette](images/calm-teal-terminal.png)

The OpenCode TUI with the active `calm-teal` theme:

![The OpenCode TUI using the calm-teal theme](images/opencode-calm-teal.png)

## Calm Teal palette

| Role | Foreground | Background | Contrast |
|---|---|---:|---:|
| Base text | `#e7ecea` | `#111718` | 15.2:1 |
| Cursor | `#111718` | `#e7ecea` | 15.2:1 |
| Active title (transmit) | `#e7ecea` | `#172b2d` | 12.4:1 |
| Active title (receive) | `#e7ecea` | `#192e31` | 11.9:1 |
| Inactive title | `#a4b2b1` | `#0e1415` | 8.5:1 |
| Accent (selection / action) | `#0b1213` | `#74acad` | 7.4:1 |
| Links / standalone accent | `#92c2c1` | `#111718` | 9.2:1 |
| Warning | `#171207` | `#d3c19b` | 10.5:1 |
| Success | `#0a160e` | `#8fbfa0` | 8.9:1 |
| Error / destructive | `#190c0b` | `#d69a95` | 8.1:1 |

ANSI palette (all at least 4.9:1 on `#111718`):

| # | ANSI | Tone | Hex | Contrast |
|---:|---|---|---|---:|
| 0 | black | muted grey | `#7c8985` | 5.0:1 |
| 1 | red | dusty rose | `#c88f8a` | 6.7:1 |
| 2 | green | sage | `#87b398` | 7.7:1 |
| 3 | yellow | sand | `#d3c19b` | 10.2:1 |
| 4 | blue | steel blue | `#7393ab` | 5.6:1 |
| 5 | magenta | mauve | `#a98eaf` | 6.2:1 |
| 6 | cyan | soft aqua | `#92c2c1` | 9.2:1 |
| 7 | white | soft white | `#d7dfdc` | 13.4:1 |
| 8 | bright black | grey (comments) | `#9aa6a2` | 7.2:1 |
| 9 | bright red | light rose | `#dbaaa5` | 8.9:1 |
| 10 | bright green | light sage | `#a4c8b1` | 9.9:1 |
| 11 | bright yellow | light sand | `#e3d3b1` | 12.3:1 |
| 12 | bright blue | light steel | `#91acc1` | 7.7:1 |
| 13 | bright magenta | light mauve | `#bea8c4` | 8.3:1 |
| 14 | bright cyan | light aqua | `#abd3d2` | 11.2:1 |
| 15 | bright white | off-white | `#e8edeb` | 15.3:1 |

The GTK3 theme uses window `#141d1f`, view `#101617`, text `#e7ecea`, and a
dark teal selection `#397073` with `#e7ecea` (4.7:1) so Adwaita's built-in
white text literals stay legible.

The numeric palette with contrast ratios is in
[`config/gnome/calm-teal-palette.json`](../config/gnome/calm-teal-palette.json).

## Akko Fakko GNOME CSS

Text is `#f4f5f2`, muted text `#b9c6d2`.

| Surface | Colour | Text contrast |
|---|---|---:|
| Window | `#0f1317` | 17.0:1 |
| View | `#12181f` | 16.3:1 |
| Headerbar / sidebar | `#151c23` | 15.7:1 |
| Card / dialog | `#1b2229` | 14.7:1 |
| Popover | `#232d38` | 12.8:1 |
| Raised | `#293540` | 11.4:1 |

| Role | Foreground | Background | Contrast |
|---|---|---:|---:|
| Selection | `#f4f5f2` | `#13243a` | 14.3:1 |
| Selection edge | `#4a6a8f` | view `#12181f` | 3.2:1 |
| Focus ring | `#f2ce45` | window `#0f1317` | 12.2:1 |
| Borders | `#6b7b8b` | card `#1b2229` | 3.7:1 |
| Accent / links | `#a8c8ff` | window `#0f1317` | 11.0:1 |
| Primary action | `#161a16` | `#f2ce45` | 11.5:1 |
| Warning | `#161a16` | `#f2ce45` | 11.5:1 |
| Success | `#0f1317` | `#9ad7cb` | 11.5:1 |
| Destructive / error | `#2a1012` | `#ffb4a8` | 10.5:1 |

All 21 pairs pass; check them against the shipped CSS with:

```bash
python3 config/gnome/check-contrast.py
```

The GTK4 sheet pins both libadwaita's `@define-color` names and the `:root`
CSS custom properties, so nothing falls back to a built-in Adwaita colour.
The GTK3 sheet does the same with `@define-color` and explicit widget rules.

## OpenCode themes

`opencode/themes/calm-teal.json` is the active theme. It uses the V2
`theme.json` schema: a complete `base` token tree plus full 9-step hue scales
and the `accent` / `interactive` / `neutral` aliases. It is dark-only, with
`#111718` backgrounds, `#eef3f1` text, `#92c2c1` cyan accents, and border and
scrollbar tones `#587577` and `#6d8d8f`. It is selected in
`~/.config/opencode/cli.json`:

```json
{
  "$schema": "https://opencode.ai/v2/cli.json",
  "theme": { "name": "calm-teal", "mode": "dark" }
}
```

The theme applies live; run `/reload` in the OpenCode TUI to force a full
reload.

`opencode/themes/softdark.json` is the earlier, warmer V1 theme: brown-black
background `#1c1a17`, navy panel `#0e1a2b`, element `#13243a`, warm grey text
`#ccc6ba`, and brass accent `#a08a63`. It is the theme named in the legacy
`~/.config/opencode/tui.json` (`"theme": "softdark"`) and is kept for V1
configs.

## Install

[`install.sh`](../install.sh) copies the user-level pieces into place:
GTK user CSS, the CalmTeal theme, the Terminator profile, the Ptyxis palette,
and both OpenCode themes. It does not change GNOME settings. Turn the
colorway on with:

```bash
gsettings set org.gnome.desktop.interface color-scheme prefer-dark
gsettings set org.gnome.desktop.interface gtk-theme CalmTeal
gsettings set org.gnome.desktop.interface accent-color blue
```

Then restart apps (or log out and back in) so GTK picks up the CSS and theme,
and restart Terminator for its chrome. Pick the **Calm Teal** palette for the
default profile in Ptyxis preferences.

Notes:

- `config/gnome/terminator/launcher` is the optional wrapper installed at
  `~/.local/bin/terminator`; it defaults `GTK_THEME=CalmTeal:dark` for
  Terminator. It assumes Terminator is unpacked under
  `~/.local/opt/terminator`; adjust `APPDIR` for another install layout. The
  `gtk-theme` setting already selects `CalmTeal` for GTK3 apps, so the wrapper
  is not required.
- Terminator reads its palette with `terminator -R`; its tab/pane CSS is read
  at startup.
- The CalmTeal theme has no GTK4 stylesheet of its own: GTK4/libadwaita apps
  are coloured by the Akko Fakko user CSS.

## Revert

```bash
gsettings set org.gnome.desktop.interface gtk-theme Adwaita
gsettings set org.gnome.desktop.interface accent-color blue
rm -f ~/.config/gtk-4.0/gtk.css ~/.config/gtk-4.0/gtk-dark.css
rm -f ~/.config/gtk-3.0/gtk.css ~/.config/gtk-3.0/gtk-dark.css
rm -rf ~/.local/share/themes/CalmTeal
```

`accent-color blue` is GNOME's default. Restore your own Terminator config
from its backup if you had one; pick another palette in Ptyxis. In OpenCode,
change `theme` in `cli.json` (or `tui.json`) and remove the theme JSON files
if you do not want them.

## Files

```
config/gnome/gtk-4.0/gtk.css              Akko Fakko user CSS, GTK4 / libadwaita
config/gnome/gtk-3.0/gtk.css              Akko Fakko user CSS, GTK3
config/gnome/themes/CalmTeal/             full GTK3 theme + Terminator chrome
config/gnome/terminator/config            Terminator profile with Calm Teal palette
config/gnome/terminator/launcher          optional Terminator wrapper
config/gnome/ptyxis/Calm Teal.palette     Ptyxis palette
config/gnome/calm-teal-palette.json       Calm Teal ANSI palette + contrast ratios
config/gnome/check-contrast.py            Akko Fakko contrast checker
opencode/themes/calm-teal.json            OpenCode V2 theme (active)
opencode/themes/softdark.json             OpenCode V1 theme (earlier palette)
```

## Credits

- The CalmTeal GTK3 theme is generated from GTK's Adwaita CSS and assets
  (Adwaita is LGPL-2.1-or-later) with the palette substituted.
- The Akko Fakko CSS and contrast checker come from the Akko Fakko macro
  tracker project, where the palette is defined. The checker here only reads
  the shipped stylesheet.
