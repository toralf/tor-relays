#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

set -euf
export LANG=C.utf8
export PATH=/usr/sbin:/usr/bin:/sbin/:/bin

[[ $# -ne 0 ]]

names=$(xargs -n 1 <<<$*)
echo " trusting $(wc -w <<<${names}) system/s ..."

todo=""
while read -r name; do
  if dig +short ${name} | grep -q .; then
    todo+=" ${name}"
  fi
done <<<${names}
echo -n "   $(wc -w <<<${todo}) found in DNS ..."
if [[ -z ${todo} ]]; then
  echo -e "\n NOT ok" >&2
  exit 1
fi

attempts=12
first=true
while ((attempts--)); do
  todo=$(
    while read -r name; do
      if ! grep -q -m 1 "^${name} " ~/.ssh/known_hosts; then
        echo ${name}
      fi
    done < <(xargs -r -n 1 <<<${todo})
  )

  echo -en "\n   $(wc -w <<<${todo}) to do ..."
  if [[ -z ${todo} ]]; then
    echo -e "\n OK"
    break
  fi

  if ! ${first}; then
    first=false
    sleep 8
  fi
  ssh-keyscan -q -4 ${todo} |
    sort |
    tee -a ~/.ssh/known_hosts >/dev/null
done

if [[ -n ${todo} ]]; then
  echo -e " NOT ok,  to do:     $(xargs <<<${todo})\n" >&2
  exit 1
fi
