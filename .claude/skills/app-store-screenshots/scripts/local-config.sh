# Source this file for local_setting, which returns a setting from Configuration/Local.xcconfig.
# The settings are secrets: capture what it returns, never print it.
local_setting() {
    local config value
    config="$(git rev-parse --show-toplevel)/Configuration/Local.xcconfig"
    value=$(sed -n -E "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*//p" "$config" | head -1 | sed -E 's#[[:space:]]*//.*$##; s/[[:space:]]+$//')
    if [[ -z $value ]]; then
        echo "Set $1 in $config." >&2
        return 1
    fi
    printf %s "$value"
}
