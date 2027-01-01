#!/bin/sh
# Plays online games between several copies of the game on this computer, with long-distance delay.
# Each line: players on each computer (host first), seats in all, mode, style, story, size, delay in ms each way, trouble.
# Afterwards every moment of the game must have been the same on every computer.
cd "$(dirname "$0")/.." || exit 1
G="${GODOT:-../godot/godot}"; T=$(mktemp -d); export G T
if [ $# -gt 0 ]; then printf '%s\n' "$@" >"$T/list"; else cat > "$T/list" <<'L'
1,1 2 party story life 1 125 plain
1,3 4 party modern fantasy 1 125 drops
2,2,1 6 party sprite space 1 125 restart
1,1,1 5 party story life 1 125 hostrestart
1,1,1 4 party story life 1 125 gone
1,1 3 party hd2d life 1 125 again
1,1,1,1,1,1,1,1 8 party story fantasy 1 125 plain
1,1 2 classic story life 1 125 plain
1,2 4 classic retro fantasy 1 125 drops
1,1,1 3 classic story space 1 125 restart
1,1 3 classic modern life 1 125 hostrestart
1,1,1 3 classic story life 1 125 gone
L
fi
cat >"$T/one.sh" <<'E2'
id=$(echo "$*" | tr ' ,' '__'); D="$T/$id"; mkdir -p "$D"
seats=$2; i=0; sum=0
for k in $(echo "$1" | tr ',' ' '); do sum=$((sum+k)); done
printf %s $sum >"$D/folks"
for k in $(echo "$1" | tr ',' ' '); do
	role=join; [ $i = 0 ] && role=host
	timeout 215 "$G" --headless --path . -s tests/online.gd -- $role "$D" $i $k $seats $3 $4 $5 $6 $7 $8 >"$D/log$i" 2>&1 &
	i=$((i+1))
done
wait
bad=$(cat "$D"/prints* 2>/dev/null | sort -u | cut -d' ' -f1 | uniq -d | head -3 | tr '\n' ' ')
echo "$*: finished $(cat "$D"/log* | grep -c DONE), left $(cat "$D"/log* | grep -c GONE) of $i; moments compared $(cat "$D"/prints* 2>/dev/null | cut -d' ' -f1 | sort | uniq -d | wc -l); different: ${bad:-none}"
grep -hE 'OVERFLOW|rror|ERROR|TIMEOUT|DONE|at: |WARN|DRIFT' "$D"/log* | cut -c1-420 | sort | uniq -c | sort -rn | head -12
E2
xargs -P 6 -L 1 sh "$T/one.sh" <"$T/list"
[ -n "$KEEP" ] && echo "$T" || rm -r "$T"
