#!/bin/bash

OK_FORGEJO="https://git.vcc.local/"
BAD_FORGEJO="https://git.vcc./notfound"
OK_AUTHELIA="https://auth.vcc.local/"
BAD_AUTHELIA="https://auth.local/notfound"

while true; do
    # 8 errori
    for i in {1..8}; do
        curl -k -s -o /dev/null "$BAD_AUTHELIA"
	echo "BAD: $i"
    done

    # 2 successi
    for i in {1..2}; do
        curl -k -s -o /dev/null  "$OK_AUTHELIA"
	echo "OK: $i"
    done

    sleep 0.1
done
