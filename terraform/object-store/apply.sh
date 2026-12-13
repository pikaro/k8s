#!/bin/bash

kubectl -n garage port-forward statefulset/garage 3903:3903 &
PID="$!"

_cleanup() {
    kill $PID
    wait $PID
}

trap _cleanup EXIT

tofu apply
