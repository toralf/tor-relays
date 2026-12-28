#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

function run_playbook() {
  if ! ./site-info.yaml --limit 'hmx,hsx,htx' --tags ${tags} -e '{ "infodir": "~/tmp/hx/'${site}'" }' \
    &>~/tmp/hx/${site}.ansible.log; then
    info "  NOT ok" >&2
  fi
}

function sync_site() {
  local site=${1?SITE NOT GIVEN}
  shift
  local srvs
  srvs=$(eval echo $*)

  if [[ -z ${srvs} ]]; then
    return
  fi

  if awk '/^PLAY RECAP/,/^$/' ~/tmp/hx/${site}.ansible.log |
    grep -v -e "^PLAY RECAP" -e " changed=0 " |
    grep -q .; then
    local srv
    for srv in ${srvs}; do
      info "  rsync ${srv} data"
      local dest log
      dest="${srv}:/var/www/${site}"
      log=~/tmp/hx/${site}.rsync.${srv}.log
      echo -e "\n# ${EPOCHSECONDS}\n# $(date -R)" >>${log}
      if ! rsync --verbose --recursive ~/tmp/hx/${site}/ ${dest} >>${log} 2>/dev/null; then
        info "    NOT ok" >&2
      fi
      info "  rsync ${srv} log"
      if ! rsync ${log} ${dest}/rsync.log &>/dev/null; then
        info "    NOT ok" >&2
      fi
    done
  fi
  pit_stop info
}

#######################################################################
set -euf
export LANG=C.utf8
export PATH=/usr/sbin:/usr/bin:/sbin/:/bin

cd $(dirname $0)/..
source ./hx/hx-lib.sh

type rsync >/dev/null

[[ -d ~/tmp/hx ]]
trap 'echo; echo stopping...; touch ~/tmp/hx/STOP-info' INT QUIT TERM EXIT

info "pid $$"

last=0
while :; do
  pit_stop info 0

  #--------------------------------------------------------------------
  site="site01"
  srvs=""
  tags="coredump,issue,trace"
  mkdir -p ~/tmp/hx/${site}/{coredump,trace}
  run_playbook
  sync_site ${site} ${srvs}

  #--------------------------------------------------------------------
  site="site02"
  srvs=""
  tags="artefact"
  mkdir -p ~/tmp/hx/${site}/artefact
  run_playbook
  sync_site ${site} ${srvs}

  #--------------------------------------------------------------------
  # run tasks below only every then and when
  if ((EPOCHSECONDS - last < 3 * 3600)); then
    continue
  fi
  last=$EPOCHSECONDS

  #--------------------------------------------------------------------
  site="site03"
  srvs=""
  tags="bug,firewall-stats"
  mkdir -p ~/tmp/hx/${site}/fw
  run_playbook
  # tar all fw stats together
  if ! tar -C ~/tmp/hx/${site}/ -cvJpf fw-$(date +%Y%m%d-%H%M%S).tar.xz ./fw; then
    info "  ${site} tar NOT ok" >&2
  fi
  rm -r ./fw
  sync_site ${site} ${srvs}
done
