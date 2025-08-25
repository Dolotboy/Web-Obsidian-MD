# Image de base LinuxServer avec KasmVNC + s6-overlay (Debian 12)
FROM ghcr.io/linuxserver/baseimage-kasmvnc:debianbookworm

LABEL org.opencontainers.image.source="https://github.com/TonCompte/obsidian-remote"
ARG OBSIDIAN_VERSION=1.9.10
ENV DEFAULT_OBSIDIAN_VERSION="${OBSIDIAN_VERSION}" \
    TITLE="Obsidian v${OBSIDIAN_VERSION}" \
    FM_HOME="/vaults"

# Paquets nécessaires pour Obsidian/Electron et utilitaires
RUN set -eux; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
      curl ca-certificates xdg-utils \
      libgtk-3-0 libnotify4 libatspi2.0-0 libsecret-1-0 libnss3 \
      libxss1 libasound2 libxshmfence1 libgbm1 libdrm2 \
      libxkbfile1 libxrandr2 libxdamage1 libxfixes3 \
      desktop-file-utils fonts-noto-color-emoji; \
    apt-get clean; \
    rm -rf /var/lib/apt/lists/*

# --- INSTALL PAR DÉFAUT AU BUILD (pour premier démarrage rapide)
RUN set -eux; \
    ARCH=amd64; \
    curl -fsSL -o /tmp/obsidian.deb \
      "https://github.com/obsidianmd/obsidian-releases/releases/download/v${DEFAULT_OBSIDIAN_VERSION}/obsidian_${DEFAULT_OBSIDIAN_VERSION}_${ARCH}.deb"; \
    dpkg -i /tmp/obsidian.deb || { apt-get update && apt-get -y -f install && dpkg -i /tmp/obsidian.deb; }; \
    rm -f /tmp/obsidian.deb; \
    apt-get clean; rm -rf /var/lib/apt/lists/*

# --- HOOK s6 : au démarrage, assure la version demandée par $OBSIDIAN_VERSION
#     (tu pourras donc updater sans rebuild: change l'env et redémarre)
RUN set -eux; mkdir -p /etc/cont-init.d; \
  cat > /etc/cont-init.d/10-obsidian-version <<'EOF'
#!/usr/bin/with-contenv bash
set -e
ARCH="amd64"
REQ_VER="${OBSIDIAN_VERSION:-${DEFAULT_OBSIDIAN_VERSION}}"
CUR_VER="$(dpkg-query -W -f='${Version}' obsidian 2>/dev/null || true)"

if [ -z "$CUR_VER" ] || [ "$CUR_VER" != "$REQ_VER" ]; then
  echo "[cont-init] Installing Obsidian ${REQ_VER} (current: ${CUR_VER:-none})"
  apt-get update
  apt-get install -y --no-install-recommends curl ca-certificates || true
  curl -fsSL -o /tmp/obsidian.deb \
    "https://github.com/obsidianmd/obsidian-releases/releases/download/v${REQ_VER}/obsidian_${REQ_VER}_${ARCH}.deb"
  dpkg -i /tmp/obsidian.deb || { apt-get -y -f install && dpkg -i /tmp/obsidian.deb; }
  rm -f /tmp/obsidian.deb
  apt-get clean; rm -rf /var/lib/apt/lists/*
fi
EOF
RUN chmod +x /etc/cont-init.d/10-obsidian-version

# --- Service s6 qui lance Obsidian dans la session graphique KasmVNC
RUN set -eux; mkdir -p /etc/services.d/obsidian
# run: attend l'X puis démarre Obsidian (user 'abc' LSIO)
RUN cat > /etc/services.d/obsidian/run <<'EOF'
#!/usr/bin/with-contenv bash
set -e
export HOME="/config"
# Attendre que le serveur X/KasmVNC soit prêt
for i in $(seq 1 30); do
  if ls /tmp/.X11-unix/X* >/dev/null 2>&1; then break; fi
  sleep 1
done
# Lancer Obsidian avec flags Electron sûrs en VNC
exec s6-setuidgid abc obsidian --no-sandbox --disable-gpu
EOF
RUN chmod +x /etc/services.d/obsidian/run

# Ports et volumes (KasmVNC web écoute sur 3000 dans cette base)
EXPOSE 3000
VOLUME ["/config","/vaults"]

# Healthcheck simple sur le portail web KasmVNC
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=5 \
  CMD curl -fsS http://127.0.0.1:3000/ >/dev/null || exit 1
