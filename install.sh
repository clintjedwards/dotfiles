#!/usr/bin/env bash
#
# Set up a fresh Arch install the way I like it: packages, fonts, config links,
# and services. Safe to run again on a machine that's already set up.
#
# Every step has a "done" check. If the check passes the step is skipped, so a
# second run only does whatever is missing. Any real file a link would replace
# is moved to <name>.bak.<timestamp> first.
#
# Each run appends one line per step to ~/.local/state/dotfiles/install.log so
# there's a history of what ran when. Full command output for the current run
# goes to a temp log, which is printed if a step fails.
#
# Before running it, the fresh install needs:
#   - A normal user with sudo. archinstall does this when you add a user and
#     give them sudo; a bare pacstrap of base doesn't even include sudo.
#   - NetworkManager as the network setup (archinstall's "NetworkManager"
#     option). This script enables it, and a second network manager like iwd
#     or systemd-networkd would fight with it after the reboot.
#   - The headers for every installed kernel, e.g. linux-zen-headers for
#     linux-zen. The nvidia driver is built against them, and without them it
#     doesn't build. nvidia-utils also blacklists nouveau, so the card ends up
#     with no driver and X won't start. Only matters on machines with nvidia.
#   - git, to clone this repo.
#
# Run as your normal user (not root) from anywhere:
#   git clone https://github.com/clintjedwards/dotfiles ~/Documents/dotfiles
#   ~/Documents/dotfiles/install.sh <machine>
#
# If a step fails (usually an AUR build), fix it and run the script again; it
# picks up where it left off. Reboot only after a clean run, because the
# display manager is enabled late. Rebooting before that gives you a plain
# text login instead of ly and i3.
#
# Most config is shared. The few things that differ between machines live in
# machines/<name>/, and the lists below get extra entries for that machine at
# the end of the Packages section. Pass the machine name on the first run.
# Later runs can leave it out; they reuse the machine ~/.config/machine
# already points at. With neither, it's `hostnamectl chassis` (desktop or
# laptop), which can't tell apart machines like the nucbox and the desktop.
#
# Other modes, neither of which changes anything:
#   install.sh --check   show which steps are done and which would run
#   install.sh --diff    list installed packages that aren't tracked below

set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOG="$(mktemp -t dotfiles-install.XXXXXX.log)"
HISTORY="$HOME/.local/state/dotfiles/install.log"

usage() {
    echo "usage: $0 [--check | --diff] [machine]"
    echo "  (no flag)  set everything up, skipping what's already done"
    echo "  --check    show what's done and what would run, change nothing"
    echo "  --diff     list installed packages that aren't tracked here"
    echo "  machine    one of: $(ls "$DOTFILES/machines" | tr '\n' ' ')"
    exit 1
}

MODE=""
MACHINE=""
for arg in "$@"; do
    case "$arg" in
        --check | --diff) MODE="$arg" ;;
        -*) usage ;;
        *) [ -z "$MACHINE" ] || usage; MACHINE="$arg" ;;
    esac
done

if [ -z "$MACHINE" ]; then
    previous="$(readlink "$HOME/.config/machine" 2>/dev/null || true)"
    if [ -n "$previous" ]; then
        MACHINE="$(basename "$previous")"
    else
        MACHINE="$(hostnamectl chassis)"
    fi
fi
if [ ! -d "$DOTFILES/machines/$MACHINE" ]; then
    echo "No machines/$MACHINE in the dotfiles. Pass one of: $(ls "$DOTFILES/machines" | tr '\n' ' ')"
    exit 1
fi

##############
# Packages   #
##############

pacman_packages=(
    # System
    base-devel git openssh rsync wget unzip zip man-db less tree strace
    net-tools cifs-utils dosfstools gptfdisk mdadm zram-generator
    pacman-contrib networkmanager cups system-config-printer acpi

    # Desktop: X, i3, and the things the i3 config calls
    xorg-server xorg-xinit xorg-xrandr xorg-xauth xorg-xev xorg-xset ly
    i3-wm i3blocks i3lock xss-lock dunst rofi autorandr arandr
    flameshot xclip imagemagick lxappearance thunar tumbler ffmpegthumbnailer
    sysstat libnotify

    # Audio and bluetooth
    pipewire pipewire-alsa pipewire-pulse wireplumber gst-plugin-pipewire
    libpulse pavucontrol bluez bluez-utils blueman

    # Graphics; the drivers themselves are per machine below
    mesa-utils

    # Fonts
    ttf-inconsolata ttf-dejavu ttf-droid ttf-meslo-nerd woff2-font-awesome

    # Shell and CLI tools
    zsh starship fzf eza bat ripgrep duf gdu htop doggo xh jq vim fastfetch

    # Apps
    ghostty firefox obsidian signal-desktop mpv gimp yt-dlp flatpak scrcpy

    # Development
    go gopls rustup rust-analyzer npm typescript-language-server
    bash-language-server marksman typst typstyle hurl tidy github-cli
    docker docker-buildx terraform ansible-core python-pip websocat vhs
    musl codebook-lsp

    # OpenSSL 3 libraries next to the system's OpenSSL 4. See
    # install_aur_packages for why.
    openssl-3

    # brother-hll2340dw needs it, but its PKGBUILD only adds it on x86_64 and
    # its .SRCINFO leaves it out, so yay never installs it and the build fails.
    lib32-glibc
)

aur_packages=(
    claude-code brother-hll2340dw ebgaramond-otf mpls-git
    scooter superhtml-bin terraform-ls arch-manwarn
)

flatpak_apps=(
    com.discordapp.Discord
    com.bambulab.BambuStudio
)

# "path in this repo:where it should live"
links=(
    "files/zsh/zshrc:$HOME/.zshrc"
    "files/gitconfig:$HOME/.gitconfig"
    "files/gpg-agent.conf:$HOME/.gnupg/gpg-agent.conf"
    "files/starship.toml:$HOME/.config/starship.toml"
    "files/ghostty.config:$HOME/.config/ghostty/config"
    "files/eastwood_theme.ghostty:$HOME/.config/ghostty/themes/eastwood"
    "files/editor/helix:$HOME/.config/helix"
    # i3 includes this machine's i3.conf and bar from here.
    "machines/$MACHINE:$HOME/.config/machine"
    "files/flameshot.ini:$HOME/.config/flameshot/flameshot.ini"
    # Global agent instructions. Claude Code only reads AGENTS.md when no
    # CLAUDE.md exists in the working dir or above, so a project with its own
    # CLAUDE.md would skip ~/AGENTS.md. ~/.claude/CLAUDE.md always loads, so it
    # just imports AGENTS.md to make sure Claude sees it everywhere.
    "files/AGENTS.md:$HOME/AGENTS.md"
    "files/claude/CLAUDE.md:$HOME/.claude/CLAUDE.md"
    "files/toggle-office-lights:$HOME/.bin/toggle-office-lights"
    "git-permalink:$HOME/.bin/git-permalink"
    # Finds sampler.lua and its list of folders through this link, so mpv's
    # own config isn't touched.
    "files/mpv-sampler/mpv-sampler:$HOME/.bin/mpv-sampler"
    "files/upload-to-weow:$HOME/.bin/upload-to-weow"
    "files/thunar-preview:$HOME/.bin/thunar-preview"
    "files/mpv/upload-to-weow.lua:$HOME/.config/mpv/scripts/upload-to-weow.lua"
    "files/mpv/input.conf:$HOME/.config/mpv/input.conf"
    "i3:$HOME/.config/i3"
    "i3/dunstrc:$HOME/.config/dunst/dunstrc"
)

# Each Claude skill is linked on its own rather than linking all of
# ~/.claude/skills, because Claude keeps its own synced skills in there too and
# those shouldn't end up in this repo, which is public. For the same reason,
# keep homelab specifics out of the homelab skill; it only points at the
# private Server Details doc.
for skill in "$DOTFILES"/files/claude/skills/*/; do
    [ -d "$skill" ] || continue
    skill="$(basename "$skill")"
    links+=("files/claude/skills/$skill:$HOME/.claude/skills/$skill")
done

# Same format as links, but under /etc, so they're linked with sudo.
system_links=(
    "files/xorg/20-keyboard-repeat.conf:/etc/X11/xorg.conf.d/20-keyboard-repeat.conf"
)

# Same format again, but copied. Root runs these, so they shouldn't be links to
# files that can be edited without sudo.
boot_files=()

# Things --diff shouldn't flag: the Arch installer sets these up (kernels,
# firmware, bootloader), this script installs them itself, or they get
# installed by hand per machine.
diff_ignore=(
    base linux linux-lts linux-lts-headers linux-zen linux-zen-headers
    linux-firmware amd-ucode efibootmgr dkms yay

    # Installed by hand only on machines that need it, so it never lands on
    # a work computer.
    steam
)

services=(
    NetworkManager.service bluetooth.service fstrim.timer ly@tty2.service
    # Trims the pacman cache weekly, which otherwise grows forever.
    paccache.timer
    # Starts Docker the first time something uses it instead of at boot, so it
    # costs nothing until it's needed.
    docker.socket
)

# Only the desktop runs ollama. Keep in sync with SYNC_LOCAL_MODEL in
# files/zsh/zshrc and the model in files/handy-cleanup.
OLLAMA_MODEL=""

# Only the laptop has WireGuard tunnels. Each name is a template in
# machines/<name>/wireguard/<name>.conf.
WIREGUARD_CONNECTIONS=()

case "$MACHINE" in
    desktop)
        pacman_packages+=(
            nvidia-open-dkms nvidia-utils nvidia-settings cpupower

            # Local LLM, used by sync-dotdocs to write commit messages.
            ollama-cuda

            # Lets handy-bin, the speech to text app, paste what it heard.
            xdotool

            # Loads the ntsync kernel module, which speeds up games in Proton.
            ntsync-autoload

            # Recording and 3D modeling
            obs-studio openscad
        )
        aur_packages+=(rpfm-bin handy-bin)
        services+=(cpupower.service ollama.service)
        links+=(
            "machines/desktop/autorandr:$HOME/.config/autorandr"
            # Handy runs this on everything it transcribes.
            "files/handy-cleanup:$HOME/.local/share/com.pais.handy/hooks/transcription"
        )
        boot_files+=(
            "machines/desktop/boot/no-kms.conf:/etc/mkinitcpio.conf.d/no-kms.conf"
            "machines/desktop/boot/systemd-initramfs.conf:/etc/mkinitcpio.conf.d/systemd-initramfs.conf"
            "machines/desktop/boot/boot-space.hook:/etc/pacman.d/hooks/boot-space.hook"
            "machines/desktop/boot/95-sync-boot.hook:/etc/pacman.d/hooks/95-sync-boot.hook"
            "machines/desktop/boot/sync-boot:/usr/local/lib/sync-boot"
            "machines/desktop/boot/check-boot-space:/usr/local/lib/check-boot-space"
        )
        OLLAMA_MODEL="gemma4:12b"
        ;;
    nucbox)
        # GEEKOM IT13 mini PC: i9-13900HK with Iris Xe graphics. X uses the
        # built-in modesetting driver, so only Vulkan and VA-API (video
        # decode for mpv and firefox) need adding. The WiFi and bluetooth
        # firmware comes with linux-firmware. power-profiles-daemon instead
        # of cpupower, like the laptop.
        pacman_packages+=(
            intel-ucode vulkan-intel intel-media-driver sof-firmware
            power-profiles-daemon
        )
        services+=(power-profiles-daemon.service)
        ;;
    laptop)
        # The laptop runs CachyOS, whose installer brings its own kernels
        # (with ZFS for the root), firmware, and a pile of base packages.
        pacman_packages+=(
            vulkan-intel intel-media-driver sof-firmware
            brightnessctl power-profiles-daemon tailscale ufw wireguard-tools
        )
        WIREGUARD_CONNECTIONS=(wg-home wg-full)
        # power-profiles-daemon instead of cpupower; they fight over the
        # same CPU settings. ufw blocks incoming connections, since the
        # laptop joins networks I don't control.
        services+=(power-profiles-daemon.service tailscaled.service ufw.service)
        links+=("machines/laptop/Xresources:$HOME/.Xresources")
        system_links+=("machines/laptop/xorg/30-touchpad.conf:/etc/X11/xorg.conf.d/30-touchpad.conf")
        diff_ignore+=(
            linux-cachyos linux-cachyos-headers linux-cachyos-zfs
            linux-cachyos-lts linux-cachyos-lts-headers linux-cachyos-lts-zfs
            zfs-utils intel-ucode chwd cachyos-keyring cachyos-mirrorlist
            cachyos-v3-mirrorlist cachyos-v4-mirrorlist cachyos-hooks
            cachyos-settings cachyos-rate-mirrors systemd-boot-manager
        )
        ;;
esac

HOME_CERT_LABEL='*.clintjedwards.home'
NAS_SHARES=(safe media)

##############
# Output     #
##############

changed=()
skipped=()

headline() {
    printf '\n\e[34m│ %s\e[0m\n' "$1"
}

record() {
    printf '%s  %-8s %s\n' "$(date '+%F %T')" "$1" "$2" >>"$HISTORY"
}

# step <name> <function>
#
# If <function>_done exists and succeeds, the step is already done and skipped.
# Otherwise <function> runs with its output going to the log. On failure we
# show the end of the log and stop.
#
# The step runs as a background job and we wait on it, because bash ignores
# `set -e` inside anything run as an `if` condition. Running it this way means
# a failing command in the middle of a step function actually stops that step.
step() {
    local name=$1 fn=$2

    if declare -F "${fn}_done" >/dev/null && "${fn}_done" >/dev/null 2>&1; then
        printf '\e[34m├\e[0m \e[2m✔ %s (already done)\e[0m\n' "$name"
        skipped+=("$name")
        record skipped "$name"
        return 0
    fi

    printf '\e[34m├\e[0m %s...' "$name"
    echo "==> $name" >>"$LOG"

    "$fn" >>"$LOG" 2>&1 &
    if wait $!; then
        printf '\r\e[2K\e[34m├\e[0m \e[32m✔\e[0m %s\n' "$name"
        changed+=("$name")
        record done "$name"
    else
        printf '\r\e[2K\e[34m├\e[0m \e[31m✘\e[0m %s\n\n' "$name"
        record failed "$name"
        tail -n 25 "$LOG"
        printf '\nFull log: %s\n' "$LOG"
        exit 1
    fi
}

# Like step, but only reports whether there's anything to do. Used by --check.
check_step() {
    local name=$1 fn=$2

    if ! declare -F "${fn}_done" >/dev/null; then
        printf '\e[34m├\e[0m \e[2m- %s (runs every time)\e[0m\n' "$name"
    elif "${fn}_done" >/dev/null 2>&1; then
        printf '\e[34m├\e[0m \e[32m✔\e[0m %s\n' "$name"
    else
        printf '\e[34m├\e[0m \e[33m●\e[0m %s (needs to run)\e[0m\n' "$name"
    fi
}

# List anything installed on this machine that the lists above don't know
# about, so the lists can stay in sync with what's actually in use.
diff_packages() {
    local known tracked
    # Both package lists count for both checks, since a package can be in the
    # AUR on Arch but in a repo on CachyOS (claude-code is).
    known="$(printf '%s\n' "${diff_ignore[@]}" "${pacman_packages[@]}" "${aur_packages[@]}" | sort -u)"

    headline "Repo packages installed but not in pacman_packages"
    comm -23 <(pacman -Qqen | sort) <(echo "$known") | sed 's/^/  /'

    # -debug packages come along with AUR builds; nobody installs them on purpose.
    headline "AUR packages installed but not in aur_packages"
    comm -23 <(pacman -Qqem | grep -v -- '-debug$' | sort) <(echo "$known") | sed 's/^/  /'

    # flatpak itself comes from pacman_packages, so it may not be here yet.
    if command -v flatpak >/dev/null; then
        tracked="$(printf '%s\n' "${flatpak_apps[@]}" | sort)"
        headline "Flatpaks installed but not in flatpak_apps"
        comm -23 <(flatpak list --app --columns=application | sort) <(echo "$tracked") | sed 's/^/  /'
    fi
}

summary() {
    printf '\n\e[32mDone.\e[0m %d changed, %d already done.\n' "${#changed[@]}" "${#skipped[@]}"
    local name
    for name in "${changed[@]}"; do
        printf '  \e[32m+\e[0m %s\n' "$name"
    done
    printf '\nHistory of every run: %s\n' "$HISTORY"
    if [ "${#changed[@]}" -gt 0 ]; then
        echo "Log out and back in to pick up any new shell, groups, or X config."
    fi
}

##############
# Steps      #
##############
#
# Each step is a function, plus an optional <function>_done that returns 0 when
# there's nothing to do.

# The gitconfig rewrites GitHub https URLs to ssh, but on a fresh machine the
# SSH key isn't installed until the last step. Cloning without the global
# config keeps these as plain https clones that don't need a key.
clone() {
    GIT_CONFIG_GLOBAL=/dev/null git clone "$@"
}

# Ours enables multilib, for 32-bit software like steam. Each machine has its
# own because the laptop's CachyOS needs its repos listed too.
PACMAN_CONF="$DOTFILES/machines/$MACHINE/pacman.conf"
install_pacman_conf_done() {
    cmp -s "$PACMAN_CONF" /etc/pacman.conf
}
install_pacman_conf() {
    sudo cp /etc/pacman.conf "/etc/pacman.conf.bak.$(date +%s)"
    sudo install -m 644 "$PACMAN_CONF" /etc/pacman.conf
}

# No done check; pacman already does nothing when everything is current.
update_system() {
    sudo pacman -Syu --noconfirm
}

# pacman -T prints whichever of the given packages aren't installed.
#
# Anything already installed as some other package's dependency gets marked
# explicit too. Otherwise removing that other package with -Rs takes it
# along; CachyOS's fish and i3 configs had pulled in zsh, fzf, eza, bat, and
# cifs-utils that way.
installed_as_dep() {
    comm -12 <(pacman -Qqd | sort) <(printf '%s\n' "$@" | sort -u)
}
install_packages_done() {
    [ -z "$(pacman -T "${pacman_packages[@]}")" ] &&
        [ -z "$(installed_as_dep "${pacman_packages[@]}")" ]
}
install_packages() {
    sudo pacman -S --needed --noconfirm "${pacman_packages[@]}"
    sudo pacman -D --asexplicit "${pacman_packages[@]}"
}

install_yay_done() {
    command -v yay
}
install_yay() {
    local dir
    dir="$(mktemp -d)"
    clone --depth 1 https://aur.archlinux.org/yay-bin.git "$dir"
    (cd "$dir" && makepkg -si --noconfirm)
    rm -rf "$dir"
}

install_aur_packages_done() {
    [ -z "$(pacman -T "${aur_packages[@]}")" ] &&
        [ -z "$(installed_as_dep "${aur_packages[@]}")" ]
}
# arch-manwarn 1.4.1 locks an openssl-sys that refuses to build against
# OpenSSL 4, which Arch moved to. Pointing the build at the openssl-3 package
# fixes it. This applies to every AUR build here, but only Rust crates that
# use openssl-sys read these. Drop it, and openssl-3 from pacman_packages,
# once the AUR package updates its Cargo.lock.
install_aur_packages() {
    OPENSSL_INCLUDE_DIR=/usr/include/openssl-3 OPENSSL_LIB_DIR=/usr/lib/openssl-3 \
        yay -S --needed --noconfirm "${aur_packages[@]}"
    sudo pacman -D --asexplicit "${aur_packages[@]}"
}

install_flatpaks_done() {
    local app
    for app in "${flatpak_apps[@]}"; do
        flatpak info "$app" || return 1
    done
}
install_flatpaks() {
    sudo flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
    sudo flatpak install -y --noninteractive flathub "${flatpak_apps[@]}"
}

install_fonts_done() {
    local font
    for font in "$DOTFILES"/files/fonts/*.ttf; do
        cmp -s "$font" "$HOME/.local/share/fonts/$(basename "$font")" || return 1
    done
}
install_fonts() {
    mkdir -p ~/.local/share/fonts
    cp "$DOTFILES"/files/fonts/*.ttf ~/.local/share/fonts/
    fc-cache
}

# The rofi launcher and power menu use themes from adi1090x/rofi, unmodified.
# Their setup script also installs the fonts those themes use.
install_rofi_themes_done() {
    [ -e ~/.config/rofi/config.rasi ]
}
install_rofi_themes() {
    local dir
    dir="$(mktemp -d)"
    clone --depth 1 https://github.com/adi1090x/rofi.git "$dir"
    (cd "$dir" && bash setup.sh)
    rm -rf "$dir"
}

link_configs_done() {
    local pair
    for pair in "${links[@]}"; do
        [ "$(readlink "${pair#*:}")" = "$DOTFILES/${pair%%:*}" ] || return 1
    done
}
link_configs() {
    # gpg complains if this isn't private, and mkdir -p would make it 755.
    install -d -m 700 ~/.gnupg

    local pair src dest
    for pair in "${links[@]}"; do
        src="$DOTFILES/${pair%%:*}"
        dest="${pair#*:}"

        if [ "$(readlink "$dest")" = "$src" ]; then
            continue
        fi

        mkdir -p "$(dirname "$dest")"
        if [ -e "$dest" ] || [ -L "$dest" ]; then
            mv "$dest" "$dest.bak.$(date +%s)"
        fi
        ln -s "$src" "$dest"
        echo "linked $dest"
    done
}

# Right-click "Upload to weow" on any file in thunar. uca.xml isn't linked from
# this repo because thunar replaces the file whenever actions are edited in
# its settings, which would break the link. So the action gets added to
# whatever's already there instead. Thunar runs the command without a shell,
# so the path has to be absolute.
THUNAR_UCA="$HOME/.config/Thunar/uca.xml"
add_thunar_action_done() {
    grep -F '<unique-id>upload-to-weow</unique-id>' "$THUNAR_UCA"
}
add_thunar_action() {
    mkdir -p "$(dirname "$THUNAR_UCA")"
    if [ ! -f "$THUNAR_UCA" ]; then
        printf '<?xml version="1.0" encoding="UTF-8"?>\n<actions>\n</actions>\n' >"$THUNAR_UCA"
    fi

    local tmp
    tmp="$(mktemp "$THUNAR_UCA.XXXXXX")"
    {
        grep -v '</actions>' "$THUNAR_UCA"
        cat <<EOF
<action>
	<icon>document-send</icon>
	<name>Upload to weow</name>
	<submenu></submenu>
	<unique-id>upload-to-weow</unique-id>
	<command>$HOME/.bin/upload-to-weow %F</command>
	<description>Copy to weow on the NAS</description>
	<range></range>
	<patterns>*</patterns>
	<audio-files/>
	<image-files/>
	<other-files/>
	<text-files/>
	<video-files/>
</action>
</actions>
EOF
    } >"$tmp"
    mv "$tmp" "$THUNAR_UCA"

    # A running thunar keeps its old list of actions until it restarts.
    thunar -q || true
}

# Space in thunar previews the selected image or video. The action goes in
# uca.xml like the one above. Its shortcut lives in accels.scm, which thunar
# also rewrites, so that gets a line added too.
THUNAR_ACCELS="$HOME/.config/Thunar/accels.scm"
THUNAR_PREVIEW_ACCEL='(gtk_accel_path "<Actions>/ThunarActions/uca-action-thunar-preview" "space")'
add_thunar_preview_done() {
    grep -F '<unique-id>thunar-preview</unique-id>' "$THUNAR_UCA" &&
        grep -Fx "$THUNAR_PREVIEW_ACCEL" "$THUNAR_ACCELS"
}
add_thunar_preview() {
    mkdir -p "$(dirname "$THUNAR_UCA")"
    if [ ! -f "$THUNAR_UCA" ]; then
        printf '<?xml version="1.0" encoding="UTF-8"?>\n<actions>\n</actions>\n' >"$THUNAR_UCA"
    fi

    if ! grep -qF '<unique-id>thunar-preview</unique-id>' "$THUNAR_UCA"; then
        local tmp
        tmp="$(mktemp "$THUNAR_UCA.XXXXXX")"
        {
            grep -v '</actions>' "$THUNAR_UCA"
            cat <<EOF
<action>
	<icon>image-x-generic</icon>
	<name>Preview</name>
	<submenu></submenu>
	<unique-id>thunar-preview</unique-id>
	<command>$HOME/.bin/thunar-preview %f</command>
	<description>Show along the bottom of the screen</description>
	<range></range>
	<patterns>*</patterns>
	<image-files/>
	<video-files/>
</action>
</actions>
EOF
        } >"$tmp"
        mv "$tmp" "$THUNAR_UCA"
    fi

    if ! grep -qsFx "$THUNAR_PREVIEW_ACCEL" "$THUNAR_ACCELS"; then
        echo "$THUNAR_PREVIEW_ACCEL" >>"$THUNAR_ACCELS"
    fi

    # Same as above, a running thunar won't notice either change.
    thunar -q || true
}

# Older copies of mpv-sampler kept their cache in ~/.vlc_durations* and put
# the lua script in mpv's own scripts folder, where its keys took over every
# mpv window. Carry the cached durations over so nothing gets probed again,
# then remove the old files. This can go once no machine has them.
SAMPLER_CACHE="$HOME/.cache/mpv-sampler"
cleanup_old_sampler_done() {
    [ ! -e ~/.vlc_durations_meta.tsv ] && [ ! -e ~/.vlc_durations.txt ] &&
        [ ! -e ~/.config/mpv/scripts/mpv_sampler.lua ]
}
cleanup_old_sampler() {
    if [ -f ~/.vlc_durations_meta.tsv ]; then
        mkdir -p "$SAMPLER_CACHE"
        # When both have the same file, the later line wins, so the new
        # cache goes second.
        cat ~/.vlc_durations_meta.tsv "$SAMPLER_CACHE/meta.tsv" 2>/dev/null >"$SAMPLER_CACHE/meta.tsv.new" || true
        mv "$SAMPLER_CACHE/meta.tsv.new" "$SAMPLER_CACHE/meta.tsv"
    fi
    rm -f ~/.vlc_durations_meta.tsv ~/.vlc_durations.txt ~/.config/mpv/scripts/mpv_sampler.lua
}

link_system_configs_done() {
    local pair
    for pair in "${system_links[@]}"; do
        [ "$(readlink "${pair#*:}")" = "$DOTFILES/${pair%%:*}" ] || return 1
    done
}
link_system_configs() {
    local pair dest
    for pair in "${system_links[@]}"; do
        dest="${pair#*:}"
        sudo mkdir -p "$(dirname "$dest")"
        sudo ln -sfn "$DOTFILES/${pair%%:*}" "$dest"
    done
}

install_boot_files_done() {
    local pair
    for pair in "${boot_files[@]}"; do
        cmp -s "$DOTFILES/${pair%%:*}" "${pair#*:}" || return 1
    done
    grep -qE '\s/boot\s.*nofail' /etc/fstab
}
install_boot_files() {
    local pair
    for pair in "${boot_files[@]}"; do
        sudo install -D -m 644 "$DOTFILES/${pair%%:*}" "${pair#*:}"
    done

    # Without nofail the system won't start when the drive with /boot is gone.
    if ! grep -qE '\s/boot\s.*nofail' /etc/fstab; then
        sudo sed -i -E 's#^([^\#]\S*\s+/boot\s+\S+\s+)(\S+)#\1\2,nofail#' /etc/fstab
    fi

    sudo mkinitcpio -P
    # The other drive is set up by hand; see the notes in sync-boot.
    if [ -e /dev/disk/by-label/BOOT2 ]; then
        sudo bash /usr/local/lib/sync-boot
    fi
}

# mdmonitor quits if mdadm has nowhere to send alerts, so without this nothing
# says when a drive fails.
RAID="$DOTFILES/machines/desktop/raid"
setup_raid_alerts_done() {
    cmp -s "$RAID/raid-alert" /usr/local/lib/raid-alert &&
        cmp -s "$RAID/alert.conf" /etc/mdadm.conf.d/alert.conf &&
        [ -f /etc/pushover.conf ]
}
setup_raid_alerts() {
    if [ ! -f /etc/pushover.conf ]; then
        printf 'form-string = "token=%s"\nform-string = "user=%s"\n' "$PUSHOVER_TOKEN" "$PUSHOVER_USER" |
            sudo install -m 600 /dev/stdin /etc/pushover.conf
    fi
    sudo install -D -m 755 "$RAID/raid-alert" /usr/local/lib/raid-alert
    sudo install -D -m 644 "$RAID/alert.conf" /etc/mdadm.conf.d/alert.conf
    sudo systemctl restart mdmonitor.service
}

# Trust the home network's wildcard cert so internal https sites work.
# No grep -q here; it exits early, trust gets SIGPIPE, and pipefail would read
# that as "not found".
trust_home_cert_done() {
    trust list | grep -F "label: $HOME_CERT_LABEL" >/dev/null
}
trust_home_cert() {
    sudo trust anchor --store "$DOTFILES/files/wildcard.clintjedwards.home.crt"
}

# One at a time, because is-enabled with a list succeeds if any of them is.
enable_services_done() {
    local service
    for service in "${services[@]}"; do
        systemctl is-enabled "$service" || return 1
    done
    id -nG | grep -qw docker
}
enable_services() {
    sudo systemctl enable "${services[@]}"
    sudo usermod -aG docker "$USER"
}

install_zsh_plugins_done() {
    [ -d ~/.zsh-syntax-highlighting ] &&
        [ "$(getent passwd "$USER" | cut -d: -f7)" = /usr/bin/zsh ]
}
install_zsh_plugins() {
    if [ ! -d ~/.zsh-syntax-highlighting ]; then
        clone --depth 1 https://github.com/zsh-users/zsh-syntax-highlighting.git ~/.zsh-syntax-highlighting
    fi
    sudo chsh -s /usr/bin/zsh "$USER"
}

setup_dev_tools_done() {
    rustup default | grep -q '^stable' &&
        [ "$(npm config get prefix)" = "$HOME/.bin/node" ]
}
setup_dev_tools() {
    rustup default stable
    mkdir -p ~/.bin/node
    npm config set prefix ~/.bin/node
}

# Helix is my fork, built from source into ~/.bin/hx. It has to be cloned to
# ~/Documents/helix because the runtime link in files/editor/helix points there.
# The fork's `make install` builds, installs, and compiles grammars, but it
# doesn't download grammar sources, so fetch those first on a fresh clone.
HELIX_SRC="$HOME/Documents/helix"
install_helix_done() {
    [ -x ~/.bin/hx ] && [ -n "$(ls -A "$HELIX_SRC/runtime/grammars" 2>/dev/null)" ]
}
install_helix() {
    # The build and --grammar fetch both clone every tree-sitter grammar with
    # git, in parallel. Same reason as clone(): without this the gitconfig
    # turns them into ssh clones, which ask about GitHub's host key once per
    # grammar and need a key this machine may not have yet.
    local -x GIT_CONFIG_GLOBAL=/dev/null

    if [ ! -d "$HELIX_SRC" ]; then
        clone https://github.com/clintjedwards/helix.git "$HELIX_SRC"
    fi

    make -C "$HELIX_SRC" build
    HELIX_RUNTIME="$HELIX_SRC/runtime" "$HELIX_SRC/target/release/hx" --grammar fetch
    make -C "$HELIX_SRC" install
}

pull_ollama_model_done() {
    ollama list | grep -F "$OLLAMA_MODEL" >/dev/null
}
pull_ollama_model() {
    # On a fresh install the service is enabled but not started until reboot,
    # and pulling needs the server up.
    sudo systemctl start ollama.service
    local i
    for i in $(seq 30); do
        ollama list >/dev/null 2>&1 && break
        sleep 1
    done
    ollama pull "$OLLAMA_MODEL"
}

setup_nas_done() {
    local share
    for share in "${NAS_SHARES[@]}"; do
        mountpoint -q "/mnt/$share" || return 1
    done
}
setup_nas() {
    # Credentials go in a root-only file. /etc/fstab is world readable, so the
    # password shouldn't live there.
    sudo install -d -m 700 /etc/cifs
    printf 'username=home\npassword=%s\n' "$NAS_PASSWORD" |
        sudo install -m 600 /dev/stdin /etc/cifs/nas

    local share
    for share in "${NAS_SHARES[@]}"; do
        sudo mkdir -p "/mnt/$share"
        if ! grep -q "^//10.0.1.9/$share " /etc/fstab; then
            # nofail keeps boot from hanging when the NAS is down.
            echo "//10.0.1.9/$share /mnt/$share cifs credentials=/etc/cifs/nas,uid=$USER,gid=$USER,_netdev,nofail 0 0" |
                sudo tee -a /etc/fstab >/dev/null
        fi
    done

    sudo systemctl daemon-reload
    sudo mount -a
}

install_keys_done() {
    [ -f ~/.ssh/id_rsa ] && [ -n "$(gpg --list-secret-keys)" ]
}
install_keys() {
    # umask so the decrypted key is never readable by anyone else, even briefly.
    umask 077
    mkdir -p ~/.ssh
    chmod 700 ~/.ssh

    gpg --batch --yes --pinentry-mode loopback --passphrase-fd 3 \
        --output ~/.ssh/id_rsa --decrypt /mnt/safe/software/id_rsa.gpg 3<<<"$KEY_PASSWORD"

    gpg --batch --yes --pinentry-mode loopback --passphrase-fd 3 \
        --decrypt /mnt/safe/software/gpg.key.gpg 3<<<"$KEY_PASSWORD" |
        gpg --batch --import
}

# The tunnel templates leave out the private key, since it's the only secret.
# It's asked for at the start and filled in here. NetworkManager keeps its own
# copy, so the filled-in files are only needed long enough to import.
setup_wireguard_done() {
    local name
    for name in "${WIREGUARD_CONNECTIONS[@]}"; do
        nmcli connection show "$name" || return 1
    done
}
setup_wireguard() {
    # nmcli names the connection after the file, so each one is written as
    # <name>.conf into a temp dir only we can read.
    local dir name template
    dir="$(mktemp -d)"
    for name in "${WIREGUARD_CONNECTIONS[@]}"; do
        if nmcli connection show "$name" >/dev/null 2>&1; then
            continue
        fi
        template="$(<"$DOTFILES/machines/$MACHINE/wireguard/$name.conf")"
        printf '%s\n' "${template//@PRIVATE_KEY@/$WG_PRIVATE_KEY}" >"$dir/$name.conf"
        sudo nmcli connection import type wireguard file "$dir/$name.conf"

        # Tunnels only come up by hand. The import turns autoconnect on, and
        # can bring the tunnel up right away, so take it back down too. The
        # "~" sends every DNS lookup to the home server while connected.
        sudo nmcli connection modify "$name" connection.autoconnect no ipv4.dns-search "~"
        sudo nmcli connection down "$name" || true
    done
    rm -rf "$dir"
}

##############
# Main       #
##############

# all_steps <runner>: runner is `step` to do the work or `check_step` to only
# report on it. Keeping one list means --check can't drift from a real run.
all_steps() {
    local run=$1

    headline "Packages"
    "$run" "Install pacman.conf" install_pacman_conf
    "$run" "Update system" update_system
    "$run" "Install packages" install_packages
    "$run" "Install yay" install_yay
    "$run" "Install AUR packages" install_aur_packages
    "$run" "Install flatpaks" install_flatpaks

    headline "Desktop"
    "$run" "Install fonts" install_fonts
    "$run" "Install rofi themes" install_rofi_themes
    "$run" "Link config files" link_configs
    "$run" "Add thunar upload action" add_thunar_action
    "$run" "Add thunar preview on space" add_thunar_preview
    "$run" "Clean up old mpv sampler files" cleanup_old_sampler
    "$run" "Link X config files" link_system_configs
    if [ "${#boot_files[@]}" -gt 0 ]; then
        "$run" "Install boot config" install_boot_files
    fi
    "$run" "Trust home network certificate" trust_home_cert
    "$run" "Enable services" enable_services
    if [ "$MACHINE" = desktop ] && { [ "$run" = check_step ] || [ -f /etc/pushover.conf ] || [ -n "$PUSHOVER_TOKEN" ]; }; then
        "$run" "Set up RAID alerts" setup_raid_alerts
    fi

    headline "Shell and tools"
    "$run" "Install zsh plugins" install_zsh_plugins
    "$run" "Set up rust and node" setup_dev_tools
    "$run" "Build helix" install_helix
    if [ -n "$OLLAMA_MODEL" ]; then
        "$run" "Download local LLM model" pull_ollama_model
    fi

    if [ "$run" = check_step ] || [[ "$want_nas$want_keys" =~ [Yy] ]]; then
        headline "NAS and keys"
    fi
    if [ "$run" = check_step ] || [[ "$want_nas" =~ ^[Yy]$ ]]; then
        "$run" "Mount NAS" setup_nas
    fi
    if [ "$run" = check_step ] || [[ "$want_keys" =~ ^[Yy]$ ]]; then
        "$run" "Install SSH and GPG keys" install_keys
    fi

    if [ "${#WIREGUARD_CONNECTIONS[@]}" -gt 0 ] &&
        { [ "$run" = check_step ] || [ -n "$WG_PRIVATE_KEY" ]; }; then
        headline "VPN"
        "$run" "Set up WireGuard tunnels" setup_wireguard
    fi
}

if [ "$EUID" -eq 0 ]; then
    echo "Run this as your normal user, not root. It uses sudo when it needs to."
    exit 1
fi

want_nas=n
want_keys=n
WG_PRIVATE_KEY=""

case "$MODE" in
    --check)
        all_steps check_step
        exit 0
        ;;
    --diff)
        diff_packages
        exit 0
        ;;
esac

mkdir -p "$(dirname "$HISTORY")"
echo "--- run started $(date '+%F %T')" >>"$HISTORY"

# Ask everything up front so the rest can run unattended. Only ask about the
# NAS and keys if those steps still have work to do. They're separate questions
# so a machine can mount the NAS without getting the keys.
NAS_PASSWORD=""
KEY_PASSWORD=""
PUSHOVER_TOKEN=""
PUSHOVER_USER=""
nas_ready=y
if ! setup_nas_done >/dev/null 2>&1; then
    read -r -p "Mount the NAS? [y/N] " want_nas
    if [[ "$want_nas" =~ ^[Yy]$ ]]; then
        read -r -s -p "NAS password: " NAS_PASSWORD
        echo
    else
        nas_ready=n
    fi
fi
# The keys are decrypted from the NAS, so only offer them if it'll be mounted.
if [ "$nas_ready" = y ] && ! install_keys_done >/dev/null 2>&1; then
    read -r -p "Install SSH and GPG keys from the NAS? [y/N] " want_keys
    if [[ "$want_keys" =~ ^[Yy]$ ]]; then
        read -r -s -p "Key decrypt password: " KEY_PASSWORD
        echo
    fi
fi

if [ "$MACHINE" = desktop ] && [ ! -f /etc/pushover.conf ]; then
    read -r -s -p "Pushover app token for RAID alerts (blank to skip): " PUSHOVER_TOKEN
    echo
    if [ -n "$PUSHOVER_TOKEN" ]; then
        read -r -s -p "Pushover user key: " PUSHOVER_USER
        echo
    fi
fi

# A new key only works once its public key is added as a peer on the server,
# so reusing the old one is less work.
if [ "${#WIREGUARD_CONNECTIONS[@]}" -gt 0 ] && ! setup_wireguard_done >/dev/null 2>&1; then
    echo "WireGuard needs this machine's private key. Reuse the old one, or make a"
    echo "new one with 'wg genkey' and add its 'wg pubkey' to the server's peers."
    read -r -s -p "WireGuard private key (empty to skip): " WG_PRIVATE_KEY
    echo
fi

sudo -v
# Keep sudo from timing out during long AUR builds. Stops when we exit.
while sleep 50; do
    kill -0 "$$" 2>/dev/null || exit
    sudo -n true
done 2>/dev/null &

all_steps step
summary
