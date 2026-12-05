#!/bin/bash
# One image, two roles. ROLE=write -> primary. ROLE=read -> replica.
set -e
ORD="${HOSTNAME##*-}"
COMMON="--gtid-mode=ON --enforce-gtid-consistency=ON"
if [ "$ROLE" = "write" ]; then
  ARGS="--server-id=1 --log-bin=mysql-bin --binlog-expire-logs-seconds=86400 $COMMON"
else
  ARGS="--server-id=$((100 + ORD)) --skip-log-bin --relay-log=relay-bin $COMMON"
  /usr/local/bin/replica-setup.sh &
fi
exec /usr/local/bin/docker-entrypoint.sh mysqld $ARGS
