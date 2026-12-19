#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

function sync_site() {
  local site=${1?SITE NOT GIVEN}
  shift
  local srvs
  srvs=$(eval echo $*)

  if awk '/^PLAY RECAP/,/^$/' ${logprefix}.${site}.ansible.log |
    grep -v -e "^PLAY RECAP" -e " changed=0 " | awk '{ print $0 }' | sort | xargs -r | grep -q .; then
    local srv dest log
    for srv in ${srvs}; do
      info "  rsync ${srv}"
      dest="${srv}:/var/www/${site}"
      log="${logprefix}.${site}.rsync.${srv}.log"
      echo -e "\n# ${EPOCHSECONDS}\n# $(date -R)" >>${log}
      if ! rsync --verbose --recursive ~/tmp/hx/${site}/ ${dest} >>${log} 2>/dev/null; then
        info "    NOT ok" >&2
      fi
      info "  rsync ${srv} log"
      if ! rsync ${log} ${dest} &>/dev/null; then
        info "    NOT ok" >&2
      fi
    done
  fi
}

function Play() {
  if ! ./site-info.yaml --limit 'hmx,hsx,htx' --tags ${tags} -e '{ "infodir": "~/tmp/hx/'${site}'" }' \
    &>${logprefix}.${site}.ansible.log; then
    info "  NOT ok" >&2
  fi

  sync_site ${site} ${srvs}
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
logprefix=~/tmp/hx/$(basename $0)

last=0
while :; do
  pit_stop info 0

  #--------------------------------------------------------------------
  site="site01"
  srvs=""
  tags="coredump,issue,trace"
  mkdir -p ~/tmp/hx/${site}/{coredump,trace}
  Play

  #--------------------------------------------------------------------
  site="site02"
  srvs=""
  tags="artefact"
  mkdir -p ~/tmp/hx/${site}/artefact
  Play

  #--------------------------------------------------------------------
  # run tasks below only every then and when
  if ((EPOCHSECONDS - last < 45 * 60)); then
    continue
  fi
  last=$EPOCHSECONDS

  #--------------------------------------------------------------------
  site="site03"
  srvs=""
  tags="firewall-stats"
  mkdir -p ~/tmp/hx/${site}/fw
  Play
done
