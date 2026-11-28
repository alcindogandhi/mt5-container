# Release do Debian (codinome): define a imagem base E o repositório do WineHQ
ARG DEBIAN_RELEASE=trixie
FROM debian:${DEBIAN_RELEASE}
ARG DEBIAN_RELEASE

# ---------------------------------------------------------------------------
# Wine — branch (stable | staging | devel) e versão exata do pacote WineHQ.
# A versão tem o sufixo da release, ex.: 11.0.0.0~trixie-1, 11.22~trixie-1.
# Liste as disponíveis com o comando no README (seção Notas).
# ---------------------------------------------------------------------------
ARG WINE_BRANCH=staging
ARG WINE_VERSION=11.22~trixie-1
ARG DEBIAN_FRONTEND=noninteractive
ARG WINETRICKS_VERSION=20260125

# ---------------------------------------------------------------------------
# 1. Repositório oficial WineHQ + i386 + Wine (pinado e travado)
# ---------------------------------------------------------------------------
RUN dpkg --add-architecture i386 \
 && apt-get update \
 && apt-get install -y --no-install-recommends wget ca-certificates gnupg2 \
 && mkdir -pm755 /etc/apt/keyrings \
 && wget -O /etc/apt/keyrings/winehq-archive.key https://dl.winehq.org/wine-builds/winehq.key \
 && wget -NP /etc/apt/sources.list.d/ https://dl.winehq.org/wine-builds/debian/dists/${DEBIAN_RELEASE}/winehq-${DEBIAN_RELEASE}.sources \
 && apt-get update \
 && apt-get install -y --install-recommends \
      winehq-${WINE_BRANCH}=${WINE_VERSION} \
      wine-${WINE_BRANCH}=${WINE_VERSION} \
      wine-${WINE_BRANCH}-amd64=${WINE_VERSION} \
      wine-${WINE_BRANCH}-i386:i386=${WINE_VERSION} \
 && apt-mark hold winehq-${WINE_BRANCH} wine-${WINE_BRANCH} wine-${WINE_BRANCH}-amd64 wine-${WINE_BRANCH}-i386 \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# 2. WM mínimo + cliente X + utilitários do Wine (sem desktop)
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
      openbox \
      xauth x11-xserver-utils x11-utils \
      dbus-x11 \
      cabextract p7zip-full unzip \
      fonts-liberation fonts-dejavu \
      winbind \
      gosu procps nano ca-certificates wget tzdata \
 && rm -rf /var/lib/apt/lists/*

# ---------------------------------------------------------------------------
# 3. winetricks
# ---------------------------------------------------------------------------
RUN wget -O /usr/local/bin/winetricks \
      "https://raw.githubusercontent.com/Winetricks/winetricks/${WINETRICKS_VERSION}/src/winetricks" \
 && chmod +x /usr/local/bin/winetricks

# ---------------------------------------------------------------------------
# 4. Usuário + scripts
# ---------------------------------------------------------------------------
RUN useradd -m -s /bin/bash -u 1000 wine

COPY bin/ /usr/local/bin/
COPY entrypoint.sh /usr/local/bin/entrypoint.sh
RUN chmod +x /usr/local/bin/entrypoint.sh \
             /usr/local/bin/mt5 \
             /usr/local/bin/metaeditor \
             /usr/local/bin/mt5-setup

ENV HOME=/home/wine \
    USER=wine \
    DISPLAY=:0 \
    XAUTHORITY=/home/wine/.Xauthority \
    WINEARCH=win64 \
    WINEDEBUG=-all \
    WINEPREFIX=/home/wine/.wine \
    WINEDLLOVERRIDES="mscoree=d;mshtml=d" \
    MT5_DIR="/home/wine/.wine/drive_c/Program Files/MetaTrader 5" \
    MT5_SETUP_URL="https://download.mql5.com/cdn/web/metaquotes.software.corp/mt5/mt5setup.exe"

VOLUME ["/home/wine/.wine"]

# O container só precisa ficar vivo: as janelas do MT5 são gerenciadas pelo
# window manager do HOST (mesmo servidor X). Não rode um WM aqui.
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
CMD ["sleep", "infinity"]
