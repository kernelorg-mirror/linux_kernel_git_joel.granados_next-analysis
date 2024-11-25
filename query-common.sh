_usage() {
    if [[ $2 -ne 0 ]]; then
        echo "$1" >&2
        exit "$2"
    fi
    echo "$1"
    exit 0
}

calc_patch_id()
{
    local commit_id="$1"
    local linux_next_dir="$2"
    patch_id=$(git -C "$linux_next_dir" show "$commit_id" | \
      git -C "$linux_next_dir" patch-id --stable | cut -d' ' -f1)
    if [ $? -ne 0 ]; then
        echo "Msg: Failed to calculate patch ID" >&2
        unset patch_id
    fi
}

cacl_subject_hash()
{
    local commit_id="$1"
    local linux_next_dir="$2"
    subject_hash=$(git -C "$linux_next_dir" log --format=%s -n 1 "$commit_id" | \
      sha256sum | cut -d' ' -f1)
    if [ $? -ne 0 ]; then
        echo "Msg: Failed to calculate subject hash" >&2
        unset subject_hash
    fi
}

parse_pr()
{
  local pr_file=$1
  local awk_sript=$(cat <<EOF
    {
      if (\$0 ~ /^The following changes since commit/) {
          gsub(":", "", \$6)
          from_commit = \$6

      } else if (\$0 ~ /for you to fetch changes up to/) {
          gsub(":", "", \$8)
          to_commit = \$8

      } else if (\$0 ~ /are available in the Git repository at:/) {
          getline; getline
          repository = \$1
          reference = \$2
      }
    } END {
      printf from_commit " " to_commit " " repository " " reference
    }
EOF
  )

  cat ${pr_file} | awk "${awk_sript}"
}

get_commits_perline()
{
  local local_git="$1"
  local remote_git="$2"
  local ref="$3"
  local from_commit="$4"
  local to_commit="$5"

  #echo $local_git $remote_git $ref $from_commit $to_commit
  git -C "${local_git}" fetch -q "${remote_git}" "${ref}"
  git -C "${local_git}" --no-pager log --pretty=format:%h "${from_commit}..${to_commit}"
}

get_commits_cs()
{
  local pr_file="$1"
  local local_git="$2"

  read from_commit to_commit repository reference <<< $(parse_pr ${pr_file})
  get_commits_perline ${local_git} ${repository} ${reference} ${from_commit} ${to_commit} | \
    tr '\n' ','
}
