#!/bin/sh
# Plays full games through the real interface, headless, a dozen at a time, or fewer on a computer with fewer cores:
# every game has a time limit, and too many at once run into it.
# Each line: who plays, seed, mini-games, mode, style, plain/contest/resume, story, size (1, 2, 4, 8).
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-../godot/godot}"; T=$(mktemp -d); export G T
N=$(nproc 2>/dev/null || echo 4); [ "$N" -gt 12 ] && N=12
cat > "$T/list" <<'L'
human,human 90 games party story plain life 8
human,bot 91 games party sprite plain fantasy 8
human,human 92 games party modern plain space 8
human,human,bot 93 games party hd2d plain life 4
human,human 94 games party retro plain fantasy 4
human,bot,human,human 95 games party pixel resume space 4
human,human,human,human,human,human,human,human 96 games party story plain fantasy 2
human,human,human,human,human,human,human,human 97 games party sprite contest space 1
human,bot,human,bot,human,bot,human 98 games party modern contest life 2
human,human,human,human,human 99 games party retro resume space 2
bot,human,human,human,human,human 40 nogames party pixel plain fantasy 1
human,human 41 games party hd2d resume life 2
human,human,human,human,human,human,human,human 42 games classic story plain life 2
human,bot,human,bot,human,bot,human,bot 43 games classic sprite resume fantasy 2
human,human,human,human,human,human 44 games classic hd2d plain space 1
human,human,human,bot,bot 45 games classic retro plain life 1
human,human,bot 80 games classic hd2d plain life 8
human,bot 81 games classic sprite plain fantasy 8
bot,human 82 games classic modern plain space 8
human,human,human,human 83 games classic retro plain space 4
human,human,bot 84 games classic pixel plain fantasy 4
human,human 85 games classic story resume life 4
human,bot,human 86 games classic hd2d resume fantasy 2
human,human 87 games classic sprite plain space 2
human,bot 88 games classic modern plain life 2
human,human 60 games classic story plain life 1
human,bot 61 games classic retro plain life 1
human,human,bot 62 games classic modern plain fantasy 1
bot,human,human,human 63 games classic pixel plain space 1
human,human,human,human 64 games classic sprite plain life 1
human,human,human,human 65 games classic hd2d plain fantasy 1
human,human 31 games party story
human,human 32 games party sprite
human,bot 33 games party hd2d
human,bot,human 34 games party modern
human,human,human,human 35 games party retro
bot,human,bot,human 36 games party pixel
human,human,human 50 nogames party story
human,human 70 games party story contest
human,human,human 71 games party story contest
human,human,human,human 72 games party sprite contest
human,bot,human,bot 73 games party hd2d contest
human,human,human,human 74 games party story contest
L
xargs -P "$N" -L 1 sh -c 'k=$1; s=$2; shift 2; timeout 280 "$G" --headless --path . -s tests/ui_play.gd -- $k - $s "$@" >"$T/$s" 2>&1 || echo "FAILED $k $s $*" >>"$T/$s"' _ <"$T/list"
grep -hE 'DONE|OVERFLOW|FAILED|rror|ERROR|TIMEOUT|at: ' "$T"/[0-9]* | sort | uniq -c
echo "finished: $(grep -l DONE "$T"/[0-9]* | wc -l) of $(wc -l <"$T/list")"
rm -r "$T"
