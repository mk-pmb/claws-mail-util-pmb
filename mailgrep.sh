#!/bin/bash
# -*- coding: utf-8, tab-width: 2 -*-


function mailgrep_cli_init () {
  export LANG{,UAGE}=en_US.UTF-8  # make error messages search engine-friendly
  local SELFPATH="$(readlink -m -- "$BASH_SOURCE"/..)"
  # cd -- "$SELFPATH" || return $?

  local UNMIME="
    decode-mime-header-value  $(: from text-transforms-pmb)
    "
  UNMIME="$(which $UNMIME |& grep -m 1 -Pe '^/')"

  mailgrep_search_all "$@" |& smart-less-pmb +G
}


function mailgrep_search_all () {
  [ "${1:0:1}" == - ] || set -- -ie "$@"
  LANG=C grep --color=always -nFC 2 "$@" -r -- . |
    mailgrep_tame_decode_control_codes |
    mailgrep_prefix_mail_dates | LANG=C sort --general-numeric-sort |
    mailgrep_render_matches
}


function mailgrep_tame_decode_control_codes () {
  sed -rf <(echo '
    s~\t~ ~g
    s~\a|\f|\r~~g
    s~\x1B\[K~~g
    s~\x1B\[0*m~\n~g
    s~\x1B\[[0-9;]+m~\a~g
    /^Binary file [^\a\n]+ matches.?$/d
    s~^\a(\S+)\n\a(-|:)\n\a([0-9]+)\n\a[:-]\n~\1\t\3\t\2~
    s~^\./~~
    /^\a?\-{2}\n?$/d
    s~\x1B\[~\x1B[2;7m^[\x1B[m~g
    s~\a([^\n\a]+)\n~\x1B[7m\1\x1B[m~g
    ')
}


function mailgrep_prefix_mail_dates () {
  local BUF= MAIL_FILE= PREV_MAIL_FILE= MAIL_HEAD= MAIL_DATE= MAIL_UTS= VAL=
  while IFS= read -r BUF; do
    [ -n "$BUF" ] || continue
    MAIL_FILE="${BUF%%$'\t'*}"; BUF="${BUF#*$'\t'}"
    [ -n "$MAIL_FILE" ] || continue
    if [ "$MAIL_FILE" != "$PREV_MAIL_FILE" ]; then
      [ -z "$PREV_MAIL_FILE" ] || echo
      MAIL_HEAD="$(sed -nre '/^$/q;p' -- "$MAIL_FILE" | sed -zre 's~\n\s+~ ~g')"
      MAIL_DATE="$(echo "$MAIL_HEAD" | sed -nre 's~^Date:\s*~~p')"
      MAIL_UTS="$(date +%s -d "$MAIL_DATE")"
      echo -n "${MAIL_UTS:-0}"
      echo -n $'\t'"$MAIL_FILE"
      for VAL in From Subject ; do
        VAL="$(echo "$MAIL_HEAD" | sed -nre "s~^$VAL"':\s*~~p')"
        [ -z "$UNMIME" ] || [ "${VAL/'=?'/}" == "$VAL" ] ||
          VAL="$("$UNMIME" "$VAL")"
        VAL="$(echo "$VAL" | tr -s '\n\r\t\f ' ' ')"
        VAL="${VAL% }"
        echo -n $'\t'"$VAL"
      done
      PREV_MAIL_FILE="$MAIL_FILE"
    fi
    echo -n $'\f'"$BUF"
  done
  echo
}




function mailgrep_render_matches () {
  local BUF= MAIL_FILE= FROM= SUBJ= LNUM= MARK= TEXT=
  while IFS= read -r BUF; do
    UTS="${BUF%%$'\t'*}"; BUF="${BUF#*$'\t'}"
    MAIL_FILE="${BUF%%$'\t'*}"; BUF="${BUF#*$'\t'}"
    FROM="${BUF%%$'\t'*}"; BUF="${BUF#*$'\t'}"
    SUBJ="${BUF%%$'\f'*}"; BUF="${BUF#*$'\f'}"
    echo
    echo -n $'\x1B[1m'
    printf -- '%(%a %F %T)T' "$UTS"
    echo -n " | $SUBJ"
    echo -n " | $FROM"
    echo -n " | $MAIL_FILE"
    echo $'\x1B[m'

    BUF+=$'\f'
    while [ -n "$BUF" ]; do
      TEXT="${BUF%%$'\f'*}"; BUF="${BUF#*$'\f'}"
      [ -n "$TEXT" ] || continue
      LNUM="${TEXT%%$'\t'*}"; TEXT="${TEXT#*$'\t'}"
      printf -v LNUM -- ' % 5d' "-$LNUM"
      MARK="${TEXT:0:1}"; TEXT="${TEXT:1}"
      case "$MARK" in
        : ) echo -n "${LNUM/-/▶}";;
        * ) echo -n "${LNUM/-/ }";;
      esac
      echo "  $TEXT"
    done
  done
}













mailgrep_cli_init "$@"; exit $?
