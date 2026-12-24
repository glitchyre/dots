# dots

My Hyprland rice on CachyOS, also set up for Artix with runit: end-4's **illogical-impulse** Quickshell shell, through the
[pctrade/end4-pC](https://github.com/pctrade/end4-pC) fork, plus my own changes, a
Quickshell login screen, and the terminal and theming configs that go with it.

## What's here

| Folder | What |
|---|---|
| `home/.config/hypr` | Hyprland (Lua config). `hyprland/` is end-4's stock config; all my changes live in `custom/` |
| `home/.config/quickshell/end4-pC` | the shell (bar, sidebars, overview, settings, lock screen, ...) |
| `home/.config/illogical-impulse` | the shell's settings |
| `home/.config/qs-greeter` | the login screen: a greetd greeter styled like end-4's lock screen |
| `home/.config/{kitty,fish,starship.toml,fuzzel,fastfetch,cava,btop,matugen,...}` | terminal, launcher and theming |
| `home/.local/bin` | small helpers the configs use (`vrr`, the greeter sync, the music scripts, ...) |
| `home/.config/{mpd,rmpc,mpDris2,beets}` | music: mpd + rmpc, with every song at the same loudness (see below) |
| `home/.config/{mpv,nvim,zed,Vencord,spicetify,paru,...}` | my settings for other apps: mpv, Neovim (LazyVim), Zed, Discord (Vencord themes), Spotify (spicetify), paru, topgrade |

Some of my changes to the shell:

- The media sidebar works from the keyboard (press `?` in it for the list), and its volume
  controls use each app's real mixer volume.
- Sidebars, overview, media controls and the equalizer show up over fullscreen games.
- Night light schedule fixes, a notification count that's actually right, and the shell
  acting as the polkit agent.
- `vrr`: per-game variable refresh rate for Hyprland's Lua config
  (`vrr --help`; in Steam: `/home/<you>/.local/bin/vrr run %command%`).

## Music

mpd plays `~/Music`, rmpc is the player in the terminal, and mpDris2 puts it on the shell's
media tab. Set the volume once and every song plays as loud as the last:

- **Even song volumes (ReplayGain):** `music-gain` measures your songs with rsgain and writes
  loudness tags; mpd plays each song or album at its tagged volume. Only tags change, never
  the audio, and nothing is compressed. Run `music-gain` after adding music (only new albums
  get measured).
- **One volume scale:** mpd's volume is put on the same scale as the shell's media tab and
  YouTube (50% = -6 dB) by `mpd-volume-bridge`, which also keeps rmpc and the
  media tab showing the same number and mutes while you hold the seek key (mpd buzzes there).

## Install

Works on Arch-based systems (Arch, CachyOS, Artix, ...) with systemd or runit. You don't
need end-4's dots installed: this brings everything the rice needs.

1. Have `paru` or `yay`. On Artix, also turn on Arch's `[extra]` repo first
   (`artix-archlinux-support`): a few packages come from there.
2. Then:

       git clone https://github.com/glitchyre/dots.git ~/dots
       cd ~/dots
       ./install.sh --dry-run     # see what it would do
       ./install.sh

   It installs the packages in `packages.txt`, the shell's Python helpers (into
   `~/.local/state/quickshell/.venv`) and the Google Sans Flex font, symlinks the configs
   into `~` (anything it replaces goes to `~/.local/share/dotfiles-backup/`), turns on
   Bluetooth, power profiles and music (mpd), and sets the GTK, icon and cursor themes.
   It doesn't install the other apps; `./install.sh apps` does (see `apps.txt`). Discord's
   Vencord and Spotify's spicetify then come from their own installers.
3. Optional, the login screen: `./install.sh greeter`. It installs greetd and **replaces
   your current display manager** (sddm, ly, ...). systemd only for now.

Without systemd (runit) there's no login screen: log in on tty1 and Hyprland starts by
itself, with its own D-Bus session and PipeWire (`artix-pipewire-launcher`).

Things to change for your machine:

- Monitors: `home/.config/hypr/monitors.lua` and `custom/monitor_overrides.lua` are set
  up for one 2560x1440 300 Hz screen.
- The default VRR mode: `VRR_DEFAULT` in `custom/general.lua`.
- Wallpaper, avatar and your name: in the shell's settings, after logging in.

## Not included

- The Osage cursor and icon pack is paid, so it isn't here. Without it you get
  Flat-Remix icons and the Bibata cursor (`custom/theme.lua` picks).
- What only fits my PC: headphone EQ, mic and tablet settings, system tweaks. Those stay
  in a private repo.

## License

GPL-3.0, like the projects it's built on:
[end-4/dots-hyprland](https://github.com/end-4/dots-hyprland) and
[pctrade/end4-pC](https://github.com/pctrade/end4-pC), which most of the shell comes from.
The login screen reuses end-4's Material shape code. The Discord and Zed themes and the
Neovim starter come from other projects: see [THIRD-PARTY.md](THIRD-PARTY.md).
