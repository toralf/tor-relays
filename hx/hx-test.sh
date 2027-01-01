#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# set -x

# goal: create golden images, run tests etc.

function printNames() {
  local bp cl

  for o in $(eval echo ${os}); do
    if [[ $o =~ ^d ]]; then
      bp=$(shuf -n 1 -e bp nobp)
      cl=$(shuf -n 1 -e cl nocl)
    elif [[ $o =~ ^u ]]; then
      bp="x"
      cl="x"
    fi
    eval echo h${1}-${o}-${arch}-${branch}-${bp}-${cl}-${mod}-${fw}-${uid}
  done |
    xargs
}

#######################################################################
set -euf
export LANG=C.utf8
export PATH=/usr/sbin:/usr/bin:/sbin/:/bin:~/bin

[[ $# -ge 2 ]]
cd $(dirname $0)/..

task=""
uid=$(printf "%07i" $$)

while getopts a:b:ef:m:o:t:u: opt; do
  case ${opt} in
  a) arch=${OPTARG} ;;
  b) branch=${OPTARG} ;; # '{cl,cs,ma}'
  e) set +e ;;           # systems will be deleted afterwards, even if the task failed
  f) fw=${OPTARG} ;;     # iptables or nftables
  o) os=${OPTARG} ;;     # Debian and Ubuntu are supported
  m) mod=${OPTARG} ;;    # use kernel modules or not
  t) task=${OPTARG} ;;   # mandatory
  u) uid=${OPTARG} ;;    # re-use running systems
  *)
    echo "unknown opt ${opt}" >&2
    exit 1
    ;;
  esac
done

arch=${arch:-'{arm,x86}'}
fw=${fw:-'{ipt,nft}'}
os=${os:-'{d13,u26}'}

trap 'echo "  ^^    systems:    ${names}" >&2' INT QUIT TERM EXIT

if [[ ${task} == "bin" ]]; then
  names=$(eval echo h{b,m,p,r,s}-${os}-${arch}-di-x-x-x-${fw}-${uid})
  time ./bin/create-server.sh ${names}
  time ./site-test-setup.yaml --limit "h?-*-${uid}"

elif [[ ${task} == "image" ]]; then
  branch=${branch:-'{lc,ma}'}
  names=$(eval echo hi-${os}-${arch}-${branch}-x-x-x-x-${uid})
  time ./bin/create-server.sh ${names}
  time ./site-test-image.yaml --limit "h?-*-${uid}"
  ./bin/clean-snapshots.sh

elif [[ ${task} == "kernel" ]]; then
  branch=${branch:-'{lc,ma}'}
  mod=${mod:-'{mod,non}'}
  names=$(printNames 'i')
  time ./bin/create-server.sh ${names}
  time ./site-test-kernel.yaml --limit "h?-*-${uid}"

elif [[ ${task} == "setup" ]]; then
  branch=${branch:-'di'}
  mod=${mod:-'x'}
  names=$(printNames '{b,m,p,r,s}')
  time ./bin/create-server.sh ${names}
  time ./site-test-setup.yaml --limit "h?-*-${uid}"

else
  echo "unknown task ${task}" >&2
  names=""
  exit 1
fi

time ./bin/delete-server.sh ${names}

trap - INT QUIT TERM EXIT
