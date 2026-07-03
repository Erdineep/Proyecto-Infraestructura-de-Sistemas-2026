FROM debian:bookworm-slim AS builder

RUN apt-get update \
    && apt-get install -y --no-install-recommends gnat \
    && rm -rf /var/lib/apt/lists/*

COPY space_invaders.adb /build/space_invaders.adb
WORKDIR /build
RUN gnatmake space_invaders.adb

FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends openssh-server libgnat-12 \
    && rm -rf /var/lib/apt/lists/* \
    && useradd -m -s /bin/sh runner \
    && mkdir -p /home/runner/.ssh \
    && chown runner:runner /home/runner/.ssh \
    && chmod 700 /home/runner/.ssh \
    && mkdir -p /run/sshd \
    && chmod 755 /run/sshd

COPY --from=builder /build/space_invaders /home/runner/space_invaders
RUN chmod +x /home/runner/space_invaders \
    && chown runner:runner /home/runner/space_invaders

RUN sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config \
    && sed -i 's/PermitRootLogin prohibit-password/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's|AuthorizedKeysFile.*|AuthorizedKeysFile /shared/authorized_keys|' /etc/ssh/sshd_config \
    && echo "AuthorizedKeysFile /shared/authorized_keys" >> /etc/ssh/sshd_config \
    && echo "AllowUsers runner" >> /etc/ssh/sshd_config

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
CMD ["/entrypoint.sh"]