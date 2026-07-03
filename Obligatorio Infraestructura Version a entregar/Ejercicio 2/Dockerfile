FROM alpine:3.20 AS builder

RUN apk add --no-cache gcc musl-dev

COPY restaurante.c /build/restaurante.c
RUN gcc -static -o /build/restaurante /build/restaurante.c -lpthread

FROM alpine:3.20

RUN apk add --no-cache openssh \
    && ssh-keygen -A \
    && adduser -D -s /bin/sh runner \
    && passwd -u runner \
    && mkdir -p /home/runner/.ssh \
    && chown runner:runner /home/runner/.ssh \
    && chmod 700 /home/runner/.ssh \
    && mkdir -p /var/empty \
    && chmod 711 /var/empty

COPY --from=builder /build/restaurante /home/runner/restaurante
RUN chmod +x /home/runner/restaurante \
    && chown runner:runner /home/runner/restaurante

RUN sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's|AuthorizedKeysFile.*|AuthorizedKeysFile /shared/authorized_keys|' /etc/ssh/sshd_config \
    && echo "AllowUsers runner" >> /etc/ssh/sshd_config

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
CMD ["/entrypoint.sh"]