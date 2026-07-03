FROM alpine:3.20

RUN apk add --no-cache openssh bash \
    && ssh-keygen -A \
    && adduser -D -s /bin/bash runner \
    && passwd -u runner \
    && mkdir -p /home/runner/.ssh \
    && chown runner:runner /home/runner/.ssh \
    && chmod 700 /home/runner/.ssh \
    && mkdir -p /var/empty \
    && chmod 711 /var/empty

COPY paddock_manager_fixed.sh /home/runner/paddock_manager_fixed.sh
COPY inventario_f1.csv /home/runner/inventario_f1.csv
COPY mercaderia/ /home/runner/mercaderia/
RUN chmod +x /home/runner/paddock_manager_fixed.sh \
    && chown -R runner:runner /home/runner/

RUN sed -i 's/#PasswordAuthentication yes/PasswordAuthentication no/' /etc/ssh/sshd_config \
    && sed -i 's/#PermitRootLogin.*/PermitRootLogin no/' /etc/ssh/sshd_config \
    && sed -i 's/#PubkeyAuthentication yes/PubkeyAuthentication yes/' /etc/ssh/sshd_config \
    && sed -i 's|AuthorizedKeysFile.*|AuthorizedKeysFile /shared/authorized_keys|' /etc/ssh/sshd_config \
    && echo "AllowUsers runner" >> /etc/ssh/sshd_config

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
CMD ["/entrypoint.sh"]