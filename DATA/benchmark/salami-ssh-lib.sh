#!/bin/sh
# shellcheck shell=bash
# salami-ssh-lib.sh — opciones SSH comunes del taller (se hace `source`).
#
# Por defecto se verifica la host key del movil contra el known_hosts real del
# usuario (~/.ssh/known_hosts, o SALAMI_KNOWN_HOSTS) con
# StrictHostKeyChecking=accept-new: una clave nueva se registra, una clave
# CAMBIADA se rechaza (aviso de MITM). La clave del proyecto es
# ~/.ssh/salami_ed25519 (override SALAMI_SSH_KEY).
#
# Si el movil cambia de IP o de host key:
#   ssh-keygen -R '[192.0.2.2]:2222'      # solo si la clave cambio
#   ssh-keyscan -p 2222 192.0.2.2 >> ~/.ssh/known_hosts
#
# Escape explicito de laboratorio (usb0, imagen recien flasheada, host key
# aun no comprobada): SALAMI_SSH_STRICT=0. Eso vuelve a
# StrictHostKeyChecking=no + UserKnownHostsFile=/dev/null; usarlo solo de
# forma consciente y documentarlo en la medida.
#
# Variables:
#   SALAMI_SSH_STRICT=0|1        (defecto 1: verifica)
#   SALAMI_KNOWN_HOSTS=RUTA      known_hosts alternativo (p. ej. del proyecto)
#   SALAMI_SSH_STRICT_CHECK=...  yes|accept-new|no explicito (override)
#
# Uso:
#   . "$(dirname "$0")/salami-ssh-lib.sh"
#   ssh -i "$KEY" -p "$PORT" $(salami_ssh_opts) root@192.0.2.2 'cmd'
salami_ssh_opts() {
    if [ "${SALAMI_SSH_STRICT:-1}" = 0 ]; then
        printf '%s\n' '-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'
    else
        printf '%s\n' "-o StrictHostKeyChecking=${SALAMI_SSH_STRICT_CHECK:-accept-new} -o UserKnownHostsFile=${SALAMI_KNOWN_HOSTS:-$HOME/.ssh/known_hosts}"
    fi
}

# Variante para scripts bash: rellena un array con las mismas opciones, sin
# depender de word splitting (evita SC2207 en shellcheck).
#   salami_ssh_opts_array SALAMI_SSH_OPTS
#   ssh ... "${SALAMI_SSH_OPTS[@]}" ...
salami_ssh_opts_array() {
    local -n _salami_dst=$1
    if [ "${SALAMI_SSH_STRICT:-1}" = 0 ]; then
        _salami_dst=(-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null)
    else
        _salami_dst=(-o StrictHostKeyChecking="${SALAMI_SSH_STRICT_CHECK:-accept-new}"
                     -o UserKnownHostsFile="${SALAMI_KNOWN_HOSTS:-$HOME/.ssh/known_hosts}")
    fi
}
