# ZDOTDIR points here, so forward login startup to the home profile if present.
[[ -f "$HOME/.zprofile" ]] && source "$HOME/.zprofile"
