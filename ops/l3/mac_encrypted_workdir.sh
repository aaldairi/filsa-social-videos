#!/usr/bin/env bash
# macOS only (NOT tested in the cloud: no macOS there). Creates a throwaway AES-256
# encrypted APFS sparse image for the restore, with a random passphrase held only in
# this shell's memory. Usage: source mac_encrypted_workdir.sh  -> sets WORK; run
# restore_verify.sh ... "$WORK"; then: restore_workdir_destroy
set -euo pipefail
IMG="$HOME/Developer/Filsa/checks/restore-$(date -u +%Y%m%dT%H%MZ).sparseimage"
_P="$(head -c 32 /dev/urandom | base64)"
printf '%s' "$_P" | hdiutil create -size 40g -type SPARSE -fs APFS -encryption AES-256 -stdinpass -volname FilsaRestore "$IMG" >/dev/null
WORK="$(printf '%s' "$_P" | hdiutil attach -stdinpass -nobrowse "$IMG" | awk -F'\t' '/FilsaRestore/{print $NF}')"
unset _P; export WORK IMG
restore_workdir_destroy() { hdiutil detach "$WORK" -force >/dev/null; rm -f "$IMG"; echo "restore image destroyed"; }
echo "encrypted workdir: $WORK"
