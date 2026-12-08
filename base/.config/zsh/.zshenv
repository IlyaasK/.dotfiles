ZDOTDIR=$HOME/.config/zsh

# uv
export PATH="$HOME/.local/bin:$PATH"

# Ensure XDG_RUNTIME_DIR for waypipe/ssh sessions
if [ -z "$XDG_RUNTIME_DIR" ]; then
    export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    mkdir -p "$XDG_RUNTIME_DIR"
    chmod 700 "$XDG_RUNTIME_DIR"
fi
