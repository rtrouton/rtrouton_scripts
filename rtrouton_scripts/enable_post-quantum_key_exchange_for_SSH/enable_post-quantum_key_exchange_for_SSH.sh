#!/bin/bash

# This script is designed to enable post-quantum key exchange to be tried first
# for SSH connections on macOS Golden Gate 27.x and later. It does this by with
# the following actions:
# 
# 1. Copying the following file, which contains the default KexAlgorithms settings
#    used by macOS:
#
# /etc/ssh/crypto/apple.conf
#
# To the following location:
#
# /etc/ssh/crypto/postquantum.conf
#
# 2. Editing /etc/ssh/crypto/postquantum.conf to change the following line from:
#
# KexAlgorithms ^ecdh-sha2-nistp256
#
# To:
#
# KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com
#
# 3. Backing up the current /etc/ssh/crypto.conf symlink file.
#
# If there is already a /etc/ssh/crypto.conf symlink file, the existing symlink
# file is backed up and named similarly to what is shown below:
#
# /etc/ssh/crypto_1696683022.bak
#
# 4. Changing the /etc/ssh/crypto.conf symlink file from pointing to:
#
# /etc/ssh/crypto/apple.conf
#
# To the following location:
#
# /etc/ssh/crypto/postquantum.conf
#
# Note: This script must be run with root privileges

# Set exit status

exitCode=0

timestamp="$(date "+%s")"
ssh_dir="/etc/ssh"
crypto_dir="${ssh_dir}/crypto"
source_file="${crypto_dir}/apple.conf"
destination_file="${crypto_dir}/postquantum.conf"
crypto_conf_symlink="${ssh_dir}/crypto.conf"
read_crypto_conf_symlink=$(/usr/bin/readlink "$crypto_conf_symlink")
crypto_conf_default_macOS_symlink_contents="crypto/apple.conf"
crypto_conf_updated_macOS_symlink_contents="crypto/postquantum.conf"
crypto_conf_symlink_backup="${crypto_conf_symlink}_${timestamp}.bak"
default_kexalgorithms_setting='KexAlgorithms ^ecdh-sha2-nistp256'
updated_kexalgorithms_setting='KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com'

# Check to see if the /etc/ssh/crypto.conf symlink file exists and has the following path:
#
# crypto/apple.conf
# 
# If symlink does not exist or the path does not match, display an error and exit the script.

if [[ ! -L "$crypto_conf_symlink" ]] || [[ "$read_crypto_conf_symlink" != "$crypto_conf_default_macOS_symlink_contents" ]]; then
    echo "ERROR: Symlink path does not match. Exiting script."
    exitCode="1"
    exit "$exitCode"
fi

# Verify if the /etc/ssh/crypto/postquantum.conf file exists

if [[ -e "$destination_file" ]]; then

# If the /etc/ssh/crypto/postquantum.conf file does exist, display an error which indicates
# that the /etc/ssh/crypto/postquantum.conf file exists. This means that an existing copy of the 
# /etc/ssh/crypto/postquantum.conf file was found and the script may have been run when it should
# not have been.

    echo "ERROR: Failed to post-quantum key exchange to be tried first for SSH connections."
    echo "PROBLEM: $destination_file file exists. New $destination_file file was not able to be created from $source_file file."
    echo "RECOMMENDED FIX: Remove $destination_file file from $crypto_dir and re-run this script."
    exitCode="1"
    exit "$exitCode"
else

# If the file does not exist, enable post-quantum key exchange to be tried first for SSH connections by 
# making a copy of the /etc/ssh/crypto/apple.conf file and edit it to change the following line from:
#
# KexAlgorithms ^ecdh-sha2-nistp256
#
# To:
#
# KexAlgorithms ^mlkem768x25519-sha256,sntrup761x25519-sha512@openssh.com

    /bin/cp -p "$source_file" "$destination_file"
    sed -i '' "s|$default_kexalgorithms_setting|$updated_kexalgorithms_setting|" "$destination_file"
fi

# Verify the /etc/ssh/crypto/postquantum.conf file has the correct line added. If not, 
# delete the /etc/ssh/crypto/postquantum.conf file and exit the script.

if ! grep -Fxq "$updated_kexalgorithms_setting" "$destination_file"; then
    echo "Error: Failed to update KexAlgorithms."
    echo "PROBLEM: $destination_file file exists but does not contain the following line:"
    echo "$updated_kexalgorithms_setting"
    rm -f "$destination_file"
    exitCode="1"
    exit "$exitCode"
fi

# Create a backup copy of the existing /etc/ssh/crypto.conf symlink

ln -s "$crypto_conf_default_macOS_symlink_contents" "$crypto_conf_symlink_backup"

# Verify that symlink was created. If symlink was not created, revert previous changes
# by deleting the /etc/ssh/crypto/postquantum.conf file.

if [[ ! -L "$crypto_conf_symlink_backup" ]]; then
    echo "ERROR: Backup $crypto_conf_symlink_backup was not created. Leaving $crypto_conf_symlink unchanged."
    rm -f "$destination_file"
    exitCode="1"
    exit "$exitCode"
fi

# Change the /etc/ssh/crypto.conf symlink file from pointing to:
#
# /etc/ssh/crypto/apple.conf
#
# To the following location:
#
# /etc/ssh/crypto/postquantum.conf

ln -sfn "$crypto_conf_updated_macOS_symlink_contents" "${crypto_conf_symlink}.new"

# Atomically update the symlink to point to the /etc/ssh/crypto/postquantum.conf file.

mv -f "${crypto_conf_symlink}.new" "$crypto_conf_symlink"

# Verify that the symlink was actually changed to point to the /etc/ssh/crypto/postquantum.conf file.
# If it doesn't match, revert all changes by deleting the /etc/ssh/crypto/postquantum.conf file and the
# symlink backup.

if [[ "$(/usr/bin/readlink "$crypto_conf_symlink")" == "$crypto_conf_default_macOS_symlink_contents" ]]; then
    echo "ERROR: $crypto_conf_symlink was not changed. Reverting back to previous SSH configuration to restore previous functionality."
    rm -f "$crypto_conf_symlink_backup"
    rm -f "${crypto_conf_symlink}.new"
    rm -f "$destination_file"
    exitCode="1"
    exit "$exitCode"
fi

# Verify final state of /etc/ssh/crypto.conf symlink. If it doesn't match, revert all changes 
# by restoring the previous symlink backup and deleting the /etc/ssh/crypto/postquantum.conf file.

if [[ "$(/usr/bin/readlink "$crypto_conf_symlink")" != "$crypto_conf_updated_macOS_symlink_contents" ]]; then
    echo "ERROR: $crypto_conf_symlink does not point to $crypto_conf_updated_macOS_symlink_contents."
    echo "Reverting back to previous SSH configuration to restore previous functionality."
    mv -f "$crypto_conf_symlink_backup" "$crypto_conf_symlink"
    rm -f "${crypto_conf_symlink}.new"
    rm -f "$destination_file"
    exitCode="1"
    exit "$exitCode"
fi

echo "SUCCESS: SSH connections should now try post-quantum algorithms first for SSH key exchange."

exit "$exitCode"