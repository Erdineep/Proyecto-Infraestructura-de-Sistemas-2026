FROM alpine:3.20

RUN apk add --no-cache openssh-client python3 curl su-exec \
    && adduser -D -s /bin/sh manager \
    && mkdir -p /home/manager/.ssh \
    && chown manager:manager /home/manager/.ssh \
    && chmod 700 /home/manager/.ssh

COPY panel.py /home/manager/panel.py
COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh \
    && chown manager:manager /home/manager/panel.py

EXPOSE 8080
CMD ["/entrypoint.sh"]