# myRsync --apply /Volumes/WD1TB/Music/yt ~/YT/Music/
# myRsync         /Volumes/WD1TB/Music/yt ~/YT/Music/

ytu() {
  ytvideo "https://www.youtube.com/watch?v=uxYEjo9hKyc&list=PLcG39LQ0cBw0" /Users/movedigital/YT/Videos/Sets
  ytvideo "https://www.youtube.com/watch?v=EfLcFwbmoHY&list=PL43snRiKtrAt-JFdSN4hEvwax-JdTEAxZ" /Users/movedigital/YT/Videos/Romanian
  ytvideo "https://www.youtube.com/watch?v=SRcnnId15BA&list=PLOPvXfPm60hA" ~/YT/Videos
}

syncMediaToTvHdd() {
  local apply=()

  if [[ "$1" == "--apply" ]]; then
    apply=(--apply)
  fi

  myRsync "${apply[@]}" /Volumes/WD1TB/Music/yt ~/YT/Music/
  myRsync "${apply[@]}" ~/YT/Videos/ /Volumes/WD/Videos/
  myRsync "${apply[@]}" ~/YT/Music/ /Volumes/WD/Music/
}

# At the very top of .bash_profile or .bashrc
case $- in
  *i*) ;;       # interactive shell, continue
  *) return ;;  # non-interactive shell; stop here
esac

# PATH_TO_PROJECTS dependents
export PATH_TO_PROJECTS="$1"
alias w="$PATH_TO_PROJECTS/weather-in-bash/hungary.sh"
# Git
. "$PATH_TO_PROJECTS"/sandbox/bash/.git-completion.bash
. "$PATH_TO_PROJECTS"/sandbox/bash/.git-prompt.sh
alias e="nano $PATH_TO_PROJECTS/sandbox/bash/.bash_profile"

export GPG_TTY=$(tty)
export GIT_PS1_SHOWDIRTYSTATE=1
# export PS1='\w$(__git_ps1 " (%s)")\$ '
# export PS1='\n\[\033[38;5;209m\]\u\[\033[m\] at \[\033[38;5;228;1m\]\h\[\033[m\] in \[\033[38;5;42;1m\]\w\[\033[31m\]$(__git_ps1 " (%s)")\[\033[m\]\n\$ '
# wrong export PS1='\e[96m\w\e[93m$(__git_ps1 " %s")\e[0m \$ '
export PS1='\[\e[96m\]\w\[\e[93m\]$(__git_ps1 " %s")\[\e[0m\] \$ '

if [ -f /usr/libexec/java_home ]; then
  export JAVA_HOME=$(/usr/libexec/java_home -v 27)
  export PATH="$JAVA_HOME/bin:$PATH"
fi

alias duall="du -sh .[^.]* */ 2>/dev/null | sort -hr"
alias tar='gtar'

# SSH
alias kodi="ssh root@192.168.125.200"
alias alarm="ssh alarm@192.168.125.201"
# alias pi="ssh pi@192.168.125.200"
alias odroid="ssh odroid@192.168.1.205"
# alias us="ssh leonard@192.168.1.202" #"ssh -p 2222 leonard@127.0.0.1"
alias us="ssh -p 2222 leonard@127.0.0.1"

# Search
alias findInJava="grep -Ril --include \*.java"
alias findInDir="grep -Ril"
alias f="grep -rnw . -e"

# Other
alias u="source ~/.bashrc"
alias c="clear"
alias x="exit"
alias ll="ls -la"
alias ec="/Applications/calibre.app//Contents/ebook-viewer.app/Contents/MacOS/ebook-convert "
alias rsc="docker run -d --name sonarqube -p 9000:9000 sonarqube"
alias mong="mongod --config /usr/local/etc/mongod.conf &"
alias redis="redis-server /usr/local/etc/redis.conf &"
alias mj="$HOME/projects/mouse_jiggler.sh"

# Git aliases
alias gf="git fetch --all --tags --prune --prune-tags --force"
alias gl="git log --oneline --all --graph --decorate --color --abbrev-commit"
# alias gl="git log --oneline --all --graph --decorate --pretty"
alias ga="git add"
alias gb="git branch"
alias gs="git status"
alias gp="gf && git pull"
alias gpu="git push"
alias gpo="git push --all odroid"
alias gpug="git push --all github"
alias gd="git diff"
alias gdc="git diff --cached"
alias gdn="git diff --numstat |  cut -d$'\t' -f 1 | paste -sd+ - | bc"
alias gdlc="git diff HEAD^ HEAD"
alias gc="git commit -S"
alias gco="git checkout"
alias gcom="gco master && gp"

myRsync() {
    local apply=false
    local source="$HOME/YT/Videos/"
    local target="/Volumes/WD/Videos/"
    local -a paths=()

    # Parse arguments (order-independent)
    for arg in "$@"; do
        if [[ "$arg" == "--apply" ]]; then
            apply=true
        else
            paths+=("$arg")
        fi
    done

    source="${paths[0]:-$source}"
    target="${paths[1]:-$target}"

    # Validate source
    if [[ ! -d "$source" ]]; then
        echo "ERROR: Source directory does not exist: $source" >&2
        return 1
    fi

    local dry_run=(-n)

    if [[ "$apply" == true ]]; then
        dry_run=()
        echo "WARNING: Applying changes, including deletions!"
    else
        echo "DRY RUN: No files will be changed."
    fi

    /opt/homebrew/bin/rsync -avh "${dry_run[@]}" \
        --delete-delay \
        --itemize-changes \
        --no-perms \
        --iconv=UTF-8,UTF-8-MAC \
        --exclude='.DS_Store' \
        --exclude='._*' \
        "$source" "$target"

    local status=$?

    if [[ $status -eq 24 ]]; then
        echo "WARNING: Some source files vanished. Synchronization incomplete." >&2
    elif [[ $status -ne 0 ]]; then
        echo "ERROR: rsync failed with exit code $status" >&2
    fi

    return "$status"
}

ytvideo() {
    if [ -z "$1" ]; then
        echo "Usage: ytvideo URL [TARGET_DIRECTORY]"
        return 1
    fi

    local url="$1"
    local target="${2:-$PWD}"
    local ytdlp="$HOME/yt-dlp-venv/bin/yt-dlp"
    local node
    local video_ids video_id existing
    local tmpdir source filename stem
    local vcodec acodec output temp_output
    local failed=0
    local ffmpeg_ok=0

    node=$(command -v node) || {
        echo "Error: Node.js not found."
        return 1
    }

    mkdir -p "$target" || return 1

    # Retrieve video IDs (supports playlists)
    video_ids=$("$ytdlp" \
        --js-runtimes "node:$node" \
        --remote-components ejs:github \
        --flat-playlist \
        --get-id "$url") || return 1

    if [ -z "$video_ids" ]; then
        echo "No videos found."
        return 1
    fi

    while IFS= read -r video_id; do
        [ -n "$video_id" ] || continue

        # Skip files already downloaded anywhere under target
        existing=$(find "$target" -type f \
            -name "*${video_id}*" -print -quit)

        if [ -n "$existing" ]; then
            echo "Skipping existing video: $video_id"
            echo "  $existing"
            continue
        fi

        echo ""
        echo "Processing video: $video_id"

        tmpdir=$(mktemp -d "${TMPDIR:-/tmp}/ytvideo.XXXXXX") || {
            failed=1
            continue
        }

        # Download best video and audio streams
        if ! "$ytdlp" \
            --js-runtimes "node:$node" \
            --remote-components ejs:github \
            --no-playlist \
            -f "bestvideo[height<=1080][fps<=60]+bestaudio/best[height<=1080][fps<=60]" \
            --merge-output-format mkv \
            -o "%(title)s [%(id)s].%(ext)s" \
            -P "$tmpdir" \
            "https://www.youtube.com/watch?v=$video_id"; then
            echo "Download failed: $video_id"
            rm -rf "$tmpdir"
            failed=1
            continue
        fi

        # Locate downloaded file
        source=$(find "$tmpdir" -type f \
            \( -name '*.mkv' -o -name '*.webm' -o -name '*.mp4' \) \
            -print -quit)

        if [ -z "$source" ]; then
            echo "Could not locate downloaded video: $video_id"
            rm -rf "$tmpdir"
            failed=1
            continue
        fi

        filename="${source##*/}"
        stem="${filename%.*}"
        output="$target/$stem.mp4"
        temp_output="$target/.${stem}.partial.mp4"

        # Detect codecs
        vcodec=$(ffprobe -v error \
            -select_streams v:0 \
            -show_entries stream=codec_name \
            -of csv=p=0 "$source")

        acodec=$(ffprobe -v error \
            -select_streams a:0 \
            -show_entries stream=codec_name \
            -of csv=p=0 "$source")

        echo "Video codec: ${vcodec:-unknown}"
        echo "Audio codec: ${acodec:-unknown}"

        ffmpeg_ok=0

        if [ "$vcodec" = "h264" ] && [ "$acodec" = "aac" ]; then
            echo "Compatible codecs detected. Remuxing without re-encoding."

            if ffmpeg -nostdin -y -i "$source" \
                -map 0:v:0 -map 0:a:0? \
                -c copy -movflags +faststart \
                "$temp_output"; then
                ffmpeg_ok=1
            fi
        else
            if ! ffmpeg -hide_banner -encoders 2>/dev/null |
                grep -q 'libx264'; then
                echo "Error: libx264 encoder is unavailable."
                rm -rf "$tmpdir"
                failed=1
                continue
            fi

            echo "Converting to TV-compatible H.264 + AAC..."

            if ffmpeg -nostdin -y -i "$source" \
                -map 0:v:0 -map 0:a:0? \
                -vf "scale=w='min(1920,iw)':h='min(1080,ih)':force_original_aspect_ratio=decrease:force_divisible_by=2,fps=60" \
                -c:v libx264 \
                -preset medium \
                -crf 23 \
                -profile:v high \
                -level:v 5.1 \
                -pix_fmt yuv420p \
                -c:a aac -b:a 192k \
                -movflags +faststart \
                "$temp_output"; then
                ffmpeg_ok=1
            fi
        fi

        # Verify output and move into final destination
        if [ "$ffmpeg_ok" -eq 1 ] && [ -s "$temp_output" ]; then
            if mv -f "$temp_output" "$output"; then
                echo "Finished: $output"
            else
                echo "Could not move output file: $output"
                rm -f "$temp_output"
                failed=1
            fi
        else
            echo "Conversion failed: $video_id"
            rm -f "$temp_output"
            failed=1
        fi

        rm -rf "$tmpdir"

    done <<< "$video_ids"

    return "$failed"
}

ytmp3() {
    "$HOME/yt-dlp-venv/bin/python" -m pip install --upgrade yt-dlp
    "$HOME/yt-dlp-venv/bin/python" -m pip install --upgrade yt-dlp-ejs

    if [ -z "$1" ]; then
        echo "Usage: ytmp3 URL [TARGET_DIRECTORY]"
        return 1
    fi

    local url="$1"
    local target="${2:-$PWD}"
    local ytdlp="$HOME/yt-dlp-venv/bin/yt-dlp"
    local video_ids video_id existing
    local failed=0

    mkdir -p "$target" || return 1

    # Extract all video IDs (supports playlists)
    video_ids=$("$ytdlp" \
        --js-runtimes "node:$(command -v node)" \
        --remote-components ejs:github \
        --flat-playlist \
        --get-id \
        "$url") || return 1

    if [ -z "$video_ids" ]; then
        echo "No videos found."
        return 1
    fi

    while IFS= read -r video_id; do
        [ -n "$video_id" ] || continue

        # Search recursively for an existing download
        existing=$(find "$target" -type f \
            -name "*${video_id}*" -print -quit)

        if [ -n "$existing" ]; then
            echo "Skipping existing audio: $video_id"
            echo "  $existing"
            continue
        fi

        echo ""
        echo "Downloading audio: $video_id"

        if ! "$ytdlp" \
            --js-runtimes "node:$(command -v node)" \
            --remote-components ejs:github \
            --no-playlist \
            --postprocessor-args "ffmpeg:-nostdin"\
            -f "bestaudio/best" \
            -x \
            --audio-format mp3 \
            --audio-quality 0 \
            -o "%(title)s [%(id)s].%(ext)s" \
            -P "$target" \
            "https://www.youtube.com/watch?v=$video_id"; then
            echo "Download failed: $video_id"
            failed=1
        fi

    done <<< "$video_ids"

    return "$failed"
}

ytdlu() {
    "$HOME/yt-dlp-venv/bin/python" -m pip install --upgrade yt-dlp
    "$HOME/yt-dlp-venv/bin/python" -m pip install --upgrade yt-dlp-ejs
}
