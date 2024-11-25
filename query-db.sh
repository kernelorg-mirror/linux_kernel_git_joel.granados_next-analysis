#!/usr/bin/env bash

BASENAME="$(basename "${BASH_SOURCE[0]}")"

USAGE="Usage: ${BASENAME} ARGS [OPTIONS]

Lists the databases where the <commit_id> is found

Args:
  -c, --commit-id <commit_id>   The id of the commit to query
  -d, --db <db_dir>             Database directory
  -n, --linux-next <next_dir>   The linux-next directory

Options:
  -h, --help                    Display this help
"

_usage() {
    if [[ $2 -ne 0 ]]; then
        echo "$1" >&2
        exit "$2"
    fi
    echo "$1"
    exit 0
}

get_query_db_opts()
{
    local short="d:c:n:h"
    local long="db:,commit-id:,linux-next:,help"

    if ! tmp=$(getopt -o "$short" --long "$long" -n "$BASENAME" -- "$@"); then
        exit 1
    fi

    eval set -- "$tmp"
    unset tmp

    while true; do
      case "$1" in
        '-c' | '--commit-id' )
          commit_id="$2"; shift 2
          ;;

        '-d' | '--db' )
          db_dir="$2"; shift 2
          ;;

        '-n' | '--linux-next' )
          linux_next_dir="$2"; shift 2
          ;;

        '-h' | '--help' )
          _usage "$USAGE" 0
          ;;

        '--' )
          shift; break
          ;;

        * )
          _usage "$USAGE" 1
          ;;
      esac
    done

    # check if needed args are thre
    if [[ ! -v commit_id || ! -v db_dir ]]; then
      echo "Error: Must define both Arguments: --commit_id and --db"
      _usage "$USAGE" 1
    fi

    # Check if db directory exists
    if [ ! -d "$db_dir" ]; then
        echo "Error: Directory '$db_dir' does not exist"
        exit 1
    fi

    # Check if git command exists
    git_ok=1
    if ! command -v git &> /dev/null; then
        git_ok=0
        echo "Msg: git command not found" >&2
    fi

    # default to current directory for linux next dir
    if [[ ! -v linux_next_dir ]]; then
      linux_next_dir="./"
    fi
}

get_query_db_opts "$@"

# Special case: list all files if commit_id is "list-tags"
if [ "$commit_id" = "list-tags" ]; then
    ls "$db_dir"/next-* 2>/dev/null | sed "s#^${db_dir}/##" | sort
    exit 0
fi

if [[ -v linux_next_dir && "$git_ok" -eq 1 ]]; then
    # Calculate patch ID
    patch_id=$(git -C "$linux_next_dir" show "$commit_id" | \
      git -C "$linux_next_dir" patch-id --stable | cut -d' ' -f1)
    if [ $? -ne 0 ]; then
        echo "Msg: Failed to calculate patch ID" >&2
        unset patch_id
    fi

    # Calculate subject hash
    subject_hash=$(git -C "$linux_next_dir" log --format=%s -n 1 "$commit_id" | \
      sha256sum | cut -d' ' -f1)
    if [ $? -ne 0 ]; then
        echo "Msg: Failed to calculate subject hash" >&2
        unset subject_hash
    fi
fi

# Find all matches and print unique filenames without path
{
    grep -l "^${commit_id}" "$db_dir"/next-* 2>/dev/null

    if [[ -v patch_id ]]; then
        grep -l "^[^\t]*\t${patch_id}" "$db_dir"/next-* 2>/dev/null
    fi

    if [[ -v subject_hash ]]; then
        grep -l "^[^\t]*\t[^\t]*\t${subject_hash}" "$db_dir"/next-* 2>/dev/null
    fi

} | sed "s#^${db_dir}/##" | sort -u
