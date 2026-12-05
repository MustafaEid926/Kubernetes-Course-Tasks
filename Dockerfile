FROM mysql:8.4
COPY entrypoint-task3.sh replica-setup.sh /usr/local/bin/
COPY initdb/ /docker-entrypoint-initdb.d/
RUN chmod +x /usr/local/bin/entrypoint-task3.sh /usr/local/bin/replica-setup.sh \
    && chmod +x /docker-entrypoint-initdb.d/*.sh
ENTRYPOINT ["/usr/local/bin/entrypoint-task3.sh"]
