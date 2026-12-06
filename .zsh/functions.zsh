if_exists() {
  command -v $1 >/dev/null 2>&1
}

sg() {
  rg --color=always --line-number --no-heading --smart-case "${*:-}" |
    fzf --ansi \
      --color "hl:-1:underline,hl+:-1:underline:reverse" \
      --border \
      --tmux=80% \
      --delimiter : \
      --preview "bat --number --color=always {1} --highlight-line {2}" \
      --header-first \
      --header="Refine search and press enter to open file (press ctrl-c to exit)" \
      --preview-window "up,60%,border-bottom,+{2}+3/3,~3" \
      --bind "enter:become(nvim {1} +{2})"
}

install() {
  SILENT=false
  SUPRESS=false
  package_name=""
  binary_name=""
  # Homebrew on macOS, apt elsewhere. CLI tools belong in mise (`mise use -g <tool>`).
  package_manager="apt"
  $IS_MACOS && package_manager="brew"
  binary_path=""
  install_cmd=""

  # Help message function
  show_help() {
    echo "Usage: install [OPTIONS] PACKAGE [BINARY_NAME] [PACKAGE_MANAGER]"
    echo ""
    echo "Install packages across different package managers"
    echo ""
    echo "Arguments:"
    echo "  PACKAGE          Name of the package to install"
    echo "  BINARY_NAME      Name of the binary to check (defaults to PACKAGE)"
    echo "  PACKAGE_MANAGER  Package manager to use (brew/apt/pacman/dnf/yum) (defaults to brew on macOS, apt elsewhere)"
    echo ""
    echo "Options:"
    echo "  -h, --help      Show this help message and exit"
    echo "  -s, --silent    Suppress all output except errors"
    echo "  -su, --suppress Suppress only 'already installed' messages"
    echo ""
    echo "Examples:"
    echo "  install bat"
    echo "  install -s bat"
    echo "  install python-pip pip apt"
    echo "  install --silent python-pip pip apt"
  }

  # Parse flags
  while [[ "$#" -gt 0 ]]; do
    case "$1" in
    -h | --help)
      show_help
      return 0
      ;;
    -s | --silent)
      SILENT=true
      ;;
    -su | --suppress)
      SUPRESS=true
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "Unknown option: $1"
      echo "Try 'install --help' for more information."
      return 1
      ;;
    *)

      # Assign positional parameters to variables
      if [ -z "$package_name" ]; then
        package_name=$1
        binary_name=$1
      elif [ -z "$binary_name" ]; then
        binary_name=$1
      else
        package_manager=$1
      fi
      ;;

    esac
    shift
  done

  # Validate required parameters
  if [ -z "$package_name" ]; then
    echo "Error: Package name is required."
    echo "Try 'install --help' for more information."
    return 1
  fi

  # Set the binary path and install command based on package manager
  case $package_manager in
  "brew")
    binary_path="$BREW_PREFIX/bin/$binary_name"
    install_cmd="$BREW_PREFIX/bin/brew install $package_name"
    ;;
  "apt")
    binary_path="/usr/bin/$binary_name"
    install_cmd="sudo apt install -y $package_name"
    ;;
  "pacman")
    binary_path="/usr/bin/$binary_name"
    install_cmd="sudo pacman -S --noconfirm $package_name"
    ;;
  "dnf")
    binary_path="/usr/bin/$binary_name"
    install_cmd="sudo dnf install -y $package_name"
    ;;
  "yum")
    binary_path="/usr/bin/$binary_name"
    install_cmd="sudo yum install -y $package_name"
    ;;
  *)
    echo "Error: Unsupported package manager: $package_manager"
    echo "Supported package managers: brew, apt, pacman, dnf, yum"
    return 1
    ;;
  esac

  # Check if the binary is already installed
  if [ ! -f $binary_path ]; then
    [ "$SILENT" = false ] && echo "(1/2) Installing $package_name..."
    if eval $install_cmd; then
      [ "$SILENT" = false ] && echo "(2/2) Successfully installed $package_name."
    else
      echo "(2/2) Error: Failed to install $package_name."
      return 1
    fi
  else
    [ "$SILENT" = false ] && [ "$SUPRESS" = false ] && echo "(1/1) $package_name is already installed."
  fi
}

uninstall() {
  SILENT=false
  SUPPRESS=false
  package_name=""
  binary_name=""
  package_manager=""

  # Help message function
  show_help() {
    echo "Usage: uninstall [OPTIONS] PACKAGE [BINARY_NAME]"
    echo ""
    echo "Uninstall packages by detecting their package manager"
    echo ""
    echo "Arguments:"
    echo "  PACKAGE          Name of the package to uninstall"
    echo "  BINARY_NAME      Name of the binary to check (defaults to PACKAGE)"
    echo ""
    echo "Options:"
    echo "  -h, --help      Show this help message and exit"
    echo "  -s, --silent    Suppress all output except errors"
    echo "  -su, --suppress Suppress only 'not found' messages"
    echo ""
    echo "Examples:"
    echo "  uninstall bat"
    echo "  uninstall -s bat"
    echo "  uninstall python-pip pip"
  }

  # Parse flags
  while [[ "$#" -gt 0 ]]; do
    case $1 in
    -h | --help)
      show_help
      return 0
      ;;
    -s | --silent)
      SILENT=true
      ;;
    -su | --suppress)
      SUPPRESS=true
      ;;
    --)
      shift
      break
      ;;
    -*)
      echo "Unknown option: $1"
      echo "Try 'uninstall --help' for more information."
      return 1
      ;;
    *)
      # Assign positional parameters
      if [ -z "$package_name" ]; then
        package_name=$1
        binary_name=$1 # Default binary name to package name
      elif [ -z "$binary_name" ]; then
        binary_name=$1
      fi
      ;;
    esac
    shift
  done

  # Validate required parameters
  if [ -z "$package_name" ]; then
    echo "Error: Package name is required"
    echo "Try 'uninstall --help' for more information."
    return 1
  fi

  # Detect package manager based on binary location
  if [ -n "$BREW_PREFIX" ] && [ -f "$BREW_PREFIX/bin/$binary_name" ]; then
    package_manager="brew"
    binary_path="$BREW_PREFIX/bin/$binary_name"
  elif [ -f "/usr/bin/$binary_name" ]; then
    # Check for apt first (Debian/Ubuntu)
    if command -v apt >/dev/null 2>&1; then
      package_manager="apt"
    # Then check for pacman (Arch)
    elif command -v pacman >/dev/null 2>&1; then
      package_manager="pacman"
    # Then check for dnf (Fedora)
    elif command -v dnf >/dev/null 2>&1; then
      package_manager="dnf"
    fi
    binary_path="/usr/bin/$binary_name"
  else
    [ "$SUPPRESS" = false ] && [ "$SILENT" = false ] && echo "Package $package_name not found or not installed"
    return 1
  fi

  # Set uninstall command based on detected package manager
  local uninstall_cmd=""
  case $package_manager in
  "brew")
    uninstall_cmd="$BREW_PREFIX/bin/brew uninstall $package_name"
    ;;
  "apt")
    uninstall_cmd="sudo apt remove -y $package_name"
    ;;
  "pacman")
    uninstall_cmd="sudo pacman -R --noconfirm $package_name"
    ;;
  "dnf")
    uninstall_cmd="sudo dnf remove -y $package_name"
    ;;
  *)
    echo "Error: Could not determine package manager for $package_name"
    return 1
    ;;
  esac

  # Uninstall the package
  [ "$SILENT" = false ] && echo "(1/2) Uninstalling $package_name using $package_manager..."
  if eval "$uninstall_cmd"; then
    [ "$SILENT" = false ] && echo "(2/2) Successfully uninstalled $package_name"
    # Verify removal
    if [ -f "$binary_path" ]; then
      echo "(1/1) Warning: Binary $binary_name still exists at $binary_path"
    fi
  else
    echo "(1/1) Error: Failed to uninstall $package_name"
    return 1
  fi
}

# Print the pid of the running session that holds a worktree lock, or nothing when the lock is
# stale. Claude Code locks the worktrees it creates while its session runs, with the reason
# "claude session <name> (pid <pid> start <starttime>)". The start time (field 22 of
# /proc/<pid>/stat) tells a live session from a reused pid.
_wt_lock_pid() {
  local pid start
  pid=$(print -r -- "$1" | sed -nE 's/.*\(pid ([0-9]+) start ([0-9]+)\).*/\1/p')
  start=$(print -r -- "$1" | sed -nE 's/.*\(pid ([0-9]+) start ([0-9]+)\).*/\2/p')
  if [[ -n "$pid" ]] && kill -0 "$pid" 2>/dev/null &&
    [[ -z "$start" || ! -r /proc/$pid/stat || $(awk '{ print $22 }' /proc/$pid/stat) == "$start" ]]; then
    print -r -- "$pid"
  fi
}

# Merge a worktree's branch into the main checkout's current branch, then remove the worktree
# and delete the branch. Run it from anywhere inside the repository.
#   wtmerge                  pick the worktree with fzf
#   wtmerge <name|branch>    e.g. `wtmerge tasks-cache-bots-perf` (a .claude/worktrees/<name>)
#   wtmerge -k <name>        merge but keep the worktree and branch
#   wtmerge -f <name>        also unlock a worktree a running session still holds
wtmerge() {
  local keep=false force=false
  while [[ "$1" == -* ]]; do
    case "$1" in
    -h | --help)
      echo "Usage: wtmerge [-k|--keep] [-f|--force] [WORKTREE_NAME|BRANCH]"
      echo "Merge a worktree's branch into the main checkout, then remove the worktree and branch."
      echo "  -k, --keep   merge only; keep the worktree and branch"
      echo "  -f, --force  unlock the worktree even if the session that locked it is still running"
      return 0
      ;;
    -k | --keep) keep=true ;;
    -f | --force) force=true ;;
    *)
      echo "wtmerge: unknown option $1" >&2
      return 1
      ;;
    esac
    shift
  done

  local main
  main=$(git worktree list --porcelain 2>/dev/null | awk 'NR == 1 { print $2 }')
  if [[ -z "$main" ]]; then
    echo "wtmerge: not inside a git repository" >&2
    return 1
  fi

  # Every worktree except the main checkout, as "<path> <branch>".
  local worktrees
  worktrees=$(git -C "$main" worktree list --porcelain | awk -v main="$main" '
    /^worktree / { path = substr($0, 10) }
    /^branch /   { if (path != main) print path, substr($0, 19) }
  ')
  if [[ -z "$worktrees" ]]; then
    echo "wtmerge: no worktrees besides $main" >&2
    return 1
  fi

  local selected
  if [[ -n "$1" ]]; then
    selected=$(print -r -- "$worktrees" | awk -v want="$1" '
      { n = split($1, parts, "/") } parts[n] == want || $2 == want || $2 == "worktree-" want
    ')
  else
    selected=$(print -r -- "$worktrees" | fzf --height=40% --reverse --prompt="merge worktree> " \
      --preview 'git -C {1} log --oneline --color=always -20 HEAD --not '"$(git -C "$main" branch --show-current)")
  fi
  if [[ -z "$selected" || $(print -r -- "$selected" | wc -l) -ne 1 ]]; then
    echo "wtmerge: no single worktree matches '${1:-}'" >&2
    return 1
  fi

  local wt_path=${selected%% *} branch=${selected##* }
  local target
  target=$(git -C "$main" branch --show-current)

  if [[ -n $(git -C "$wt_path" status --porcelain) ]]; then
    echo "wtmerge: $wt_path has uncommitted changes; commit or discard them first" >&2
    return 1
  fi
  if [[ -n $(git -C "$main" status --porcelain --untracked-files=no) ]]; then
    echo "wtmerge: $main has uncommitted changes on $target" >&2
    return 1
  fi

  # A locked worktree can't be removed; unlock it unless a running session still holds it.
  local lock
  lock=$(git -C "$main" worktree list --porcelain | awk -v wt="$wt_path" '
    /^worktree / { path = substr($0, 10) }
    /^locked/    { if (path == wt) print (length($0) > 7 ? substr($0, 8) : "(no reason)") }
  ')
  if [[ -n "$lock" && "$keep" == false ]]; then
    local pid
    pid=$(_wt_lock_pid "$lock")
    if [[ -n "$pid" && "$force" == false ]]; then
      echo "wtmerge: $wt_path is locked by a running session: $lock" >&2
      echo "  Exit that session (pid $pid) first, or rerun with -f to unlock it anyway." >&2
      return 1
    fi
    [[ -n "$pid" ]] && echo "Unlocking $wt_path (held by running pid $pid)." ||
      echo "Unlocking $wt_path (stale lock: $lock)."
    git -C "$main" worktree unlock "$wt_path" || return 1
  fi

  echo "Merging $branch into $target:"
  git -C "$main" log --oneline "$target..$branch"
  git -C "$main" merge --ff-only "$branch" 2>/dev/null || git -C "$main" merge --no-edit "$branch" || {
    echo "wtmerge: merge failed; resolve it in $main (the worktree was kept)" >&2
    return 1
  }

  if [[ "$keep" == true ]]; then
    echo "Merged; kept $wt_path and $branch."
    return 0
  fi

  # Don't leave the shell in a directory that's about to disappear.
  [[ "$PWD" == "$wt_path" || "$PWD" == "$wt_path"/* ]] && cd "$main"
  # Ignored files (node_modules, build output) don't block the removal; untracked ones do.
  git -C "$main" worktree remove "$wt_path" && git -C "$main" branch -d "$branch" &&
    echo "Merged $branch into $target, removed $wt_path and deleted the branch."
}

# Remove worktrees picked in fzf (tab marks several), then delete their branches when they're
# merged into the main checkout's current branch. Run it from anywhere inside the repository.
#   wtrm             pick the worktrees with fzf
#   wtrm <query>     start fzf filtered by <query>
#   wtrm -m          list only the worktrees whose branch is already merged
#   wtrm -f          also remove dirty worktrees and ones a running session holds
#   wtrm -D          delete the branches even when they aren't merged
#   wtrm -k          keep the branches
#   wtrm -y          don't ask before removing
wtrm() {
  local force=false force_branch=false keep_branch=false merged_only=false yes=false
  while [[ "$1" == -* ]]; do
    case "$1" in
    -h | --help)
      echo "Usage: wtrm [-m] [-f] [-D|-k] [-y] [QUERY]"
      echo "Pick git worktrees with fzf (tab marks several) and remove them and their merged branches."
      echo "  -m, --merged        list only worktrees whose branch is merged into the main checkout"
      echo "  -f, --force         remove worktrees with uncommitted changes, and unlock ones a running session holds"
      echo "  -D, --force-branch  delete the branches even when they aren't merged"
      echo "  -k, --keep-branch   keep the branches"
      echo "  -y, --yes           don't ask before removing"
      return 0
      ;;
    -m | --merged) merged_only=true ;;
    -f | --force) force=true ;;
    -D | --force-branch) force_branch=true ;;
    -k | --keep-branch) keep_branch=true ;;
    -y | --yes) yes=true ;;
    --)
      shift
      break
      ;;
    *)
      echo "wtrm: unknown option $1" >&2
      return 1
      ;;
    esac
    shift
  done

  if ! if_exists fzf; then
    echo "wtrm: fzf is not installed" >&2
    return 1
  fi

  local main target
  main=$(git worktree list --porcelain 2>/dev/null | awk 'NR == 1 { print substr($0, 10) }')
  if [[ -z "$main" ]]; then
    echo "wtrm: not inside a git repository" >&2
    return 1
  fi
  target=$(git -C "$main" branch --show-current)

  # Every worktree except the main checkout, as "<path> <branch> <head> <lock reason>" separated by
  # \x1f (a tab is whitespace to `read`, which would merge empty fields). "-" marks an empty field.
  local -A branch_of lock_of head_of
  local -a paths
  local wt_path branch head lock
  while IFS=$'\x1f' read -r wt_path branch head lock; do
    paths+=("$wt_path")
    branch_of[$wt_path]=$branch head_of[$wt_path]=$head lock_of[$wt_path]=$lock
  done < <(git -C "$main" worktree list --porcelain | awk '
    function flush() { if (++n > 1) printf "%s\x1f%s\x1f%s\x1f%s\n", path, branch, head, lock }
    /^worktree / { if (path != "") flush(); path = substr($0, 10); branch = "-"; head = "-"; lock = "-" }
    /^HEAD /     { head = substr($0, 6, 7) }
    /^branch /   { branch = substr($0, 19) }
    /^locked/    { lock = length($0) > 7 ? substr($0, 8) : "(no reason)" }
    END          { if (path != "") flush() }
  ')
  if (( ${#paths} == 0 )); then
    echo "wtrm: no worktrees besides $main" >&2
    return 1
  fi

  # One fzf line per worktree: the path (hidden, handed back on enter), then branch, tags and path.
  local -a lines tags
  local label merged tag_text
  for wt_path in "${paths[@]}"; do
    branch=${branch_of[$wt_path]}
    merged=false
    [[ "$branch" != "-" && -n "$target" && "$branch" != "$target" ]] &&
      git -C "$main" merge-base --is-ancestor "refs/heads/$branch" "refs/heads/$target" 2>/dev/null &&
      merged=true
    [[ "$merged_only" == true && "$merged" == false ]] && continue

    tags=()
    [[ "$merged" == true ]] && tags+=(merged)
    if [[ ! -d "$wt_path" ]]; then
      tags+=(missing)
    elif [[ -n $(git -C "$wt_path" status --porcelain 2>/dev/null) ]]; then
      tags+=(dirty)
    fi
    [[ "${lock_of[$wt_path]}" != "-" ]] && tags+=(locked)

    # Pad the plain text, then color it: escape codes would count toward the width.
    [[ "$branch" == "-" ]] && label="(detached ${head_of[$wt_path]})" || label=$branch
    label=$(printf '%-40s' "$label")
    tag_text=$(printf '%-21s' "${(j: :)tags}")
    tag_text=${tag_text//merged/$'\e[32mmerged\e[0m'}
    tag_text=${tag_text//missing/$'\e[35mmissing\e[0m'}
    tag_text=${tag_text//dirty/$'\e[31mdirty\e[0m'}
    tag_text=${tag_text//locked/$'\e[33mlocked\e[0m'}
    lines+=("$wt_path"$'\t'$'\e[1;34m'"$label"$'\e[0m '"$tag_text "$'\e[2m'"${wt_path/#$HOME/~}"$'\e[0m')
  done
  if (( ${#lines} == 0 )); then
    echo "wtrm: no merged worktrees${target:+ in $target}" >&2
    return 1
  fi

  local picked
  picked=$(print -rl -- "${lines[@]}" | fzf --multi --ansi --height=60% --reverse \
    --delimiter=$'\t' --with-nth=2.. --query="$*" --prompt="remove worktree> " \
    --header="tab: mark  ctrl-a: mark all  enter: remove marked" --bind=ctrl-a:toggle-all \
    --preview-window=right,55% \
    --preview="git -C {1} -c color.status=always status --short --branch 2>/dev/null || echo 'directory is missing'; echo; git -C {1} log --oneline --color=always -15 HEAD${target:+ --not ${(q)target}} 2>/dev/null") ||
    return 0
  local -a selected=("${(@f)$(print -r -- "$picked" | cut -f1)}")

  echo "Removing:"
  for wt_path in "${selected[@]}"; do
    branch=${branch_of[$wt_path]}
    echo "  ${wt_path/#$HOME/~}  ($([[ "$branch" == "-" ]] && echo "detached" || echo "$branch"))"
  done
  if [[ "$yes" == false ]]; then
    read -q "?Remove ${#selected} worktree(s)? [y/N] " || {
      echo
      return 1
    }
    echo
  fi

  local -a remove_flags
  [[ "$force" == true ]] && remove_flags=(--force)
  local failed=0 pid out
  for wt_path in "${selected[@]}"; do
    branch=${branch_of[$wt_path]} lock=${lock_of[$wt_path]}

    if [[ -d "$wt_path" && "$force" == false && -n $(git -C "$wt_path" status --porcelain 2>/dev/null) ]]; then
      echo "wtrm: skipped $wt_path: it has uncommitted changes (commit or discard them, or rerun with -f)" >&2
      ((++failed))
      continue
    fi
    if [[ "$lock" != "-" ]]; then
      pid=$(_wt_lock_pid "$lock")
      if [[ -n "$pid" && "$force" == false ]]; then
        echo "wtrm: skipped $wt_path: a running session holds it (pid $pid); exit it or rerun with -f" >&2
        ((++failed))
        continue
      fi
      git -C "$main" worktree unlock "$wt_path" || {
        ((++failed))
        continue
      }
    fi

    # Don't leave the shell in a directory that's about to disappear.
    [[ "$PWD" == "$wt_path" || "$PWD" == "$wt_path"/* ]] && cd "$main"
    if [[ -d "$wt_path" ]]; then
      git -C "$main" worktree remove "${remove_flags[@]}" "$wt_path" || {
        ((++failed))
        continue
      }
    else
      # The directory is already gone: drop the stale admin entry.
      git -C "$main" worktree prune || {
        ((++failed))
        continue
      }
    fi
    echo "Removed ${wt_path/#$HOME/~}"

    [[ "$branch" == "-" || "$keep_branch" == true ]] && continue
    if out=$(git -C "$main" branch -d "$branch" 2>&1); then
      echo "Deleted branch $branch"
    elif [[ "$force_branch" == true ]]; then
      git -C "$main" branch -D "$branch"
    else
      echo "Kept branch $branch: ${${(f)out}[1]#error: } (rerun with -D to delete it anyway)"
    fi
  done
  (( failed == 0 ))
}
