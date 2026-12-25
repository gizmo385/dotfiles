#!/usr/bin/env bash
set -eo pipefail

# Let's get some more verbose output when we're building the container
if [ -n "$BUILDING_DOTFILES_CONTAINER" ]; then
    set -x
fi

###################################################################################################
### Update the dotfiles repo
###################################################################################################
SCRIPT_SOURCE=$(realpath "${BASH_SOURCE[0]}")
DOTFILES_DIR=$(dirname "$SCRIPT_SOURCE")
DOTFILES_GIT_DIR="${DOTFILES_DIR}/.git"

if [ ! -d "$DOTFILES_GIT_DIR" ]; then
    echo "Expected ${DOTFILES_DIR} to be dotfiles git repo, but found no git directory! Aborting..."
    exit 1
fi

# Pull the most updated copy
if [ -z "$BUILDING_DOTFILES_CONTAINER" ]; then
    git --git-dir "${DOTFILES_GIT_DIR}" fetch
    git --git-dir "${DOTFILES_GIT_DIR}" rebase --autostash FETCH_HEAD
fi


###################################################################################################
### Installing nix if necessary and sourcing the nix environment
###################################################################################################
NIX_SOURCE_SCRIPT=""
find_nix_install() {
    # Figure out which script to source
    if [[ -f /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]]; then
        NIX_SOURCE_SCRIPT="/nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh"
    elif [[ -f $HOME/.nix-profile/etc/profile.d/nix.sh ]]; then
        NIX_SOURCE_SCRIPT="$HOME/.nix-profile/etc/profile.d/nix.sh"
    fi
}

## Install nix if necessary
find_nix_install
if [[ -z "${NIX_SOURCE_SCRIPT}" ]]; then
    curl -L https://nixos.org/nix/install | sh
    find_nix_install
fi

. $NIX_SOURCE_SCRIPT

# Copy some configs over
mkdir -p "$HOME/.config/home-manager"
mkdir -p "$HOME/.config/nix"

# Ensure the configs exist
ln -sf "${DOTFILES_DIR}/modules/home.nix" "${HOME}/.config/home-manager/home.nix"

ln -sf "${DOTFILES_DIR}/configs/nix.conf" "${HOME}/.config/nix/nix.conf"

###################################################################################################
### Remove the old binary cache configuration from the nix daemon
###################################################################################################
# Earlier versions of this script wrote an attic binary cache into /etc/nix/nix.conf for daemon
# installs. That cache is no longer used, so strip the block we managed (if it is still there).
SYSTEM_NIX_CONF="/etc/nix/nix.conf"
CACHE_BLOCK_START="# >>> managed by dotfiles: binary cache >>>"
CACHE_BLOCK_END="# <<< managed by dotfiles: binary cache <<<"

remove_cache_block() {
    local tmp

    sudo -v || return 1
    tmp=$(mktemp) || return 1

    awk -v s="$CACHE_BLOCK_START" -v e="$CACHE_BLOCK_END" \
        '$0==s{f=1} !f{print} $0==e{f=0}' "$SYSTEM_NIX_CONF" > "$tmp" || { rm -f "$tmp"; return 1; }

    # cp rather than mv, so the file keeps its existing root ownership and mode.
    sudo cp "$tmp" "$SYSTEM_NIX_CONF" || { rm -f "$tmp"; return 1; }
    rm -f "$tmp"

    # The daemon only re-reads nix.conf on restart.
    if [[ "$(uname -s)" == "Darwin" ]]; then
        sudo launchctl kickstart -k system/org.nixos.nix-daemon || return 1
    elif command -v systemctl > /dev/null; then
        sudo systemctl restart nix-daemon || return 1
    fi
}

ensure_old_cache_removed() {
    [ -S /nix/var/nix/daemon-socket/socket ] || return 0
    [ -z "$BUILDING_DOTFILES_CONTAINER" ] || return 0
    [ -z "$CODER" ] || return 0

    # Nothing to clean up: notably no sudo prompt.
    grep -qxF "$CACHE_BLOCK_START" "$SYSTEM_NIX_CONF" 2>/dev/null || return 0

    echo "Removing the old binary cache configuration from ${SYSTEM_NIX_CONF} (requires sudo)..."
    if ! remove_cache_block; then
        echo "WARNING: could not remove the old binary cache from ${SYSTEM_NIX_CONF}." >&2
        echo "WARNING: delete the '${CACHE_BLOCK_START}' block by hand." >&2
    fi
}

ensure_old_cache_removed

USE_NEW_NIX=1 nix run .#setupDotfiles
