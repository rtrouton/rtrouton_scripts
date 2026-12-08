#!/bin/bash
#
# Reverts the changes made by the enable_post-quantum_key_exchange_for_SSH.sh script.
#
# It takes the following actions:
#
# 1. Checking the current target of the /etc/ssh/crypto.conf symlink.
#
# 2. If the /etc/ssh/crypto.conf symlink points to crypto/postquantum.conf
#    instead of crypto/apple.conf, repoints the symlink to crypto/apple.conf.
#
# 3. Remove the /etc/ssh/crypto/postquantum.conf file and any of the 
#    /etc/ssh/crypto.conf_<timestamp>.bak backup files left by the 
#    enable_post-quantum_key_exchange_for_SSH.sh script.
#
# If the symlink change fails, or the symlink does not point to crypto/apple.conf afterward, this script exits
# without deleting crypto/postquantum.conf or the crypto.conf symlink backup files. The symlink may still point
# to crypto/postquantum.conf in that case and deleting the /etc/ssh/crypto/postquantum.conf file may make the symlink
# point to a non-existent file location. In that case, investigate the /etc/ssh/crypto.conf symlink before re-running
# this script.
#
# Note: This script must be run with root privileges

# Set exit status

exitCode=0

ssh_dir="/etc/ssh"
crypto_conf_symlink="${ssh_dir}/crypto.conf"
crypto_conf_default_macOS_symlink_contents="crypto/apple.conf"
crypto_conf_updated_macOS_symlink_contents="crypto/postquantum.conf"
destination="/etc/ssh/crypto/postquantum.conf"

symlink_error() {
    echo "ERROR: $*" >&2
    rm -f "${crypto_conf_symlink}.new"
    exitCode="1"
    exit "$exitCode"
}

# Checks /etc/ssh/crypto.conf symlink and verifies that it is a symlink. If not, the script
# leaves /etc/ssh/crypto.conf alone, recommends investigation and exits with an error.

if [[ ! -L "$crypto_conf_symlink" ]]; then
    echo "ERROR: $crypto_conf_symlink is not a symlink, which is not the expected situation." >&2
    echo "RECOMMENDED Action: Check $crypto_conf_symlink and see why it is not a symlink." >&2
    exitCode="1"
    exit "$exitCode"
fi

# Read where the /etc/ssh/crypto.conf symlink currently points.

target=$(/usr/bin/readlink "$crypto_conf_symlink")

if [[ "$target" == "$crypto_conf_updated_macOS_symlink_contents" ]]; then

    # If the /etc/ssh/crypto.conf symlink points to crypto/postquantum.conf
    # instead of crypto/apple.conf, repoints the symlink to crypto/apple.conf.

    ln -sfn "$crypto_conf_default_macOS_symlink_contents" "${crypto_conf_symlink}.new" || symlink_error "Failed to create ${crypto_conf_symlink}.new."

    # Atomically update the /etc/ssh/crypto.conf symlink to point to the crypto/apple.conf file.

    mv -f "${crypto_conf_symlink}.new" "$crypto_conf_symlink" || symlink_error "Failed to move ${crypto_conf_symlink}.new into place."
    
    # The link now should point to crypto/apple.conf. Re-read the target variable for the following clean-up actions.
    
    target=$(/usr/bin/readlink "$crypto_conf_symlink")
    
    if [[ "$target" != "$crypto_conf_default_macOS_symlink_contents" ]]; then
        symlink_error "$crypto_conf_symlink does not point to $crypto_conf_default_macOS_symlink_contents after the symlink was updated."
    fi

elif [[ "$target" == "" ]]; then

    # If the /etc/ssh/crypto.conf symlink points to a null value, the script
    # leaves the symlink alone, reports that the value is empty and exits with an error.

    echo "ERROR: $crypto_conf_symlink points to a null value, which is not the expected file location." >&2
    exitCode="1"
    exit "$exitCode"    

elif [[ "$target" != "$crypto_conf_default_macOS_symlink_contents" ]]; then

    # If the /etc/ssh/crypto.conf symlink points to somewhere unexpected and not a null value,
    #  the script leaves the symlink alone, reports what it points to and exits with an error.

    echo "ERROR: $crypto_conf_symlink points to $target, which is not the expected file location." >&2
    exitCode="1"
    exit "$exitCode"
fi

# If the /etc/ssh/crypto.conf symlink is correctly pointing to crypto/apple.conf, remove the modified
# copy of the crypto config, any orphaned symlink files and any symlink backup files left by the
# enable_post-quantum_key_exchange_for_SSH.sh script.

if [[ "$target" == "$crypto_conf_default_macOS_symlink_contents" ]]; then
    if ! rm -f "$destination" "${crypto_conf_symlink}"_*.bak "${crypto_conf_symlink}.new"; then
        echo "ERROR: One or more files which should be removed by this script could not be removed." >&2
        echo "RECOMMENDED Action: Check permissions on $destination and the ${crypto_conf_symlink}_*.bak files, then re-run this script." >&2
        exitCode="1"
        exit "$exitCode"
    fi
fi

echo "SUCCESS: Reverted $crypto_conf_symlink to $crypto_conf_default_macOS_symlink_contents and removed $destination and the crypto.conf backup files."

exit "$exitCode"
