#!/bin/bash
# Runs in the background on read replicas. Points the replica at mysql-write-0 and starts replication.
M="mysql -h127.0.0.1 --protocol=tcp -uroot -p${MYSQL_ROOT_PASSWORD}"
until mysqladmin -h127.0.0.1 --protocol=tcp -uroot -p"${MYSQL_ROOT_PASSWORD}" --silent ping; do sleep 3; done
if ! $M -e "SHOW REPLICA STATUS\G" 2>/dev/null | grep -q "Source_Host"; then
  until mysql -h "${SOURCE_HOST}" -urepl -p"${REPL_PASSWORD}" -e "SELECT 1" >/dev/null 2>&1; do
    echo "waiting for ${SOURCE_HOST}..."; sleep 3
  done
  $M -e "CHANGE REPLICATION SOURCE TO SOURCE_HOST='${SOURCE_HOST}', SOURCE_USER='repl', SOURCE_PASSWORD='${REPL_PASSWORD}', SOURCE_AUTO_POSITION=1, GET_SOURCE_PUBLIC_KEY=1; START REPLICA;"
fi
$M -e "SET GLOBAL read_only=ON; SET GLOBAL super_read_only=ON;"
echo "replica configured"
