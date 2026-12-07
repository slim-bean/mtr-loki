#!/bin/sh
: "${MTR_TARGET:=8.8.8.8}"

while true; do
	# Check mtr's exit status directly: grep's status cannot tell us if mtr failed.
	if report=$(mtr --no-dns --gracetime 1 --report --csv -c 10 -- "$MTR_TARGET"); then
		printf '%s\n' "$report" | grep -v -e 'Mtr_Version,' -e '^$'
	else
		sleep 30
	fi
done
