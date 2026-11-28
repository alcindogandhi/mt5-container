# mt5-container — MetaTrader 5 (terminal + MetaEditor) sob Wine 11.22 (Debian 13)

Container para rodar o **MetaTrader 5** (terminal e IDE MetaEditor) via **Wine
11.22** (staging) num container **Debian 13 (trixie)**, sem instalar Wine no host. Renderiza no **servidor X11 do host** (uso
local), então o desempenho é praticamente nativo — sem camada VNC.

## Arquitetura

- **1 container, 1 WINEPREFIX** (`/home/wine/.wine`, volume `mt5-prefix`).
  Terminal e MetaEditor são a mesma instalação e compartilham a pasta `MQL5/`.
- **Sem WM no container** — as janelas do MT5 usam o servidor X do host, então
  são o window manager do host que as decora e move. O container só fica vivo
  (`sleep infinity`). (`openbox` vem instalado para o modo Xephyr, se quiser.)
- Apps abertas via `docker compose exec` (ou **F4** no terminal abre o MetaEditor).
- MT5 roda em modo **`/portable`**: config, logs e históricos ficam sob a pasta
  de instalação (volume `mt5-prefix`); a `MQL5/` é bind mount de `./MQL5` no host.
- Wine `11.22~trixie-1` do repositório oficial WineHQ (branch `staging`, a
  mesma do script oficial da MetaQuotes), pinado e travado com `apt-mark hold`;
  arquitetura i386 habilitada. Release do Debian, branch e versão do Wine são
  build args (`DEBIAN_RELEASE`, `WINE_BRANCH`, `WINE_VERSION`).

## Pré-requisitos no host

- **Podman** (rootless) + `podman-compose` — testado no Fedora. Os comandos
  `docker compose ...` abaixo valem igual como `podman compose ...`.
  O `docker-compose.yml` usa `userns_mode: keep-id` (uid 1000 do host = usuário
  `wine` do container) e `label=disable` (SELinux), que são opções do Podman;
  para usar com **Docker**, remova `userns_mode` e `user: root` do compose.
- Servidor X (Xorg, ou Wayland com Xwayland — o padrão hoje)
- Liberar acesso local ao X (uma vez por sessão):

```bash
xhost +local:
```

## Uso

```bash
# 1. build + sobe o container (primeiro boot instala fontes no prefixo)
docker compose up -d --build

# 2. instala o MT5 (GUI do instalador aparece via X do host)
docker compose exec mt5 mt5-setup
#    ou instalador do seu broker:
#    docker compose exec mt5 mt5-setup https://download.mql5.com/.../broker5setup.exe

# 3. usar
docker compose exec mt5 mt5           # terminal
docker compose exec mt5 metaeditor    # IDE  (ou tecle F4 dentro do terminal)
```

Compilar um EA pela linha de comando (útil para CI):

```bash
docker compose exec mt5 metaeditor /compile:"MQL5\Experts\MeuEA.mq5" /log
```

## Atalho no GNOME

`metatrader-5.desktop` + `mt5-launcher` abrem o MT5 direto do menu de aplicativos
(ícone: `icon.png`). O launcher sobe o container se ele estiver parado.

```bash
chmod +x mt5-launcher
mkdir -p ~/.local/share/applications
sed "s|@REPO@|$PWD|g" metatrader-5.desktop > ~/.local/share/applications/metatrader-5.desktop
update-desktop-database ~/.local/share/applications
```

Botão direito no ícone → **MetaEditor (IDE)** abre a IDE.
O `metatrader-5.desktop` do repositório usa o marcador `@REPO@` no lugar do
caminho; o `sed` acima o troca pela pasta atual (rode-o de dentro do repositório).
Se mover o repositório, rode-o de novo.

### Ícone certo na dash quando o MT5 está rodando

O container **precisa ter o mesmo hostname do host**. Se não tiver, a janela do
MT5 vem com `WM_CLIENT_MACHINE` diferente, o Mutter a classifica como "remota" e
o GNOME mostra um ícone genérico (triângulo + engrenagem) numa entrada separada
da dash. (`StartupWMClass=terminal64.exe` já está certo — é só o hostname.)

O `docker-compose.yml` usa `hostname: ${HOST_HOSTNAME:-mt5}`, lido do arquivo
`.env`. Ele é gerado automaticamente pelo `mt5-launcher`; para `docker compose`
na mão, gere uma vez:

```bash
echo "HOST_HOSTNAME=$(hostname)" > .env
```

`.env` é ignorado pelo git (é específico da máquina).

## Fontes MQL5 no host

A pasta `MQL5/` do MT5 é um **bind mount** de `./MQL5` (já configurado no
`docker-compose.yml`). Edite `./MQL5/Experts`, `./MQL5/Indicators`, etc. com o
editor que quiser no host; no MetaEditor é só recompilar (F7). O `.gitignore`
já ignora `*.ex5` e logs de compilação.

- **`./MQL5` não faz parte deste repositório** (está no `.gitignore`): ela é um
  repositório git próprio, no MQL5 Algo Forge. Num clone novo, crie a pasta
  **antes** de subir o container — o Podman não cria a origem de um bind mount
  (falha com "no such file or directory"):
  ```bash
  git clone https://forge.mql5.io/<usuario>/mql5.git MQL5   # seus fontes
  # ou, para começar do zero:
  mkdir MQL5
  ```
- **Setup novo (MT5 ainda não instalado):** com `./MQL5` vazia, o `mt5-setup`
  popula os arquivos padrão dentro dela.
- **Já tinha MT5 instalado antes do mount:** copie o conteúdo pra fora primeiro —
  ```bash
  docker compose cp "mt5:/home/wine/.wine/drive_c/Program Files/MetaTrader 5/MQL5" ./MQL5
  docker compose up -d
  ```

Requisito de permissão: seu usuário no host e o usuário `wine` do container são
ambos **uid 1000**. Se o seu não for, ajuste com o build arg (`useradd -u`) ou
rode `sudo chown -R 1000:1000 ./MQL5`.

## Variáveis / ajustes

| Item | Onde | Observação |
|---|---|---|
| `DISPLAY` | env | herdado do host; ajuste se usar `:1` |
| `TZ` | env | fuso do container (padrão `America/Sao_Paulo`) |
| `MT5_DIR` | env | mude se o instalador do broker usar outra pasta |
| `WINE_VERSION` | build arg | outra versão do Wine |
| `ipc: host` | compose | habilita MIT-SHM do X (importante p/ desempenho) |
| `devices: /dev/dri` | compose | aceleração 2D opcional |
| PulseAudio | compose | descomente 2 linhas para som dos alertas |

## Notas

- **Wayland**: funciona via Xwayland; mantenha `xhost +local:` e `DISPLAY`
  apontando para o display do Xwayland (geralmente `:0` ou `:1`).
- **Strategy Tester / otimização**: usa todos os núcleos; não limite CPU no
  compose se for otimizar EAs.
- **`mt5setup.exe` da MetaQuotes** é um instalador web (baixa o cliente na hora);
  precisa de rede no container. O diálogo "instalar Wine Gecko" pode ser
  cancelado — o MT5 não depende dele.
- **Trocar de versão do Wine**: veja as disponíveis com
  `curl -s https://dl.winehq.org/wine-builds/debian/dists/trixie/main/binary-amd64/Packages.gz | gunzip | grep -E '^(Package|Version):' | paste - - | grep winehq`.
- **"A debugger has been found running in your system"**: é a proteção
  anti-debug do MT5 (o processo sai com código 222). Afeta o Wine 10.3 até o
  11.5 e o **stable 11.0** ([bug 58043](https://bugs.winehq.org/show_bug.cgi?id=58043),
  corrigido no 11.6). Com o build 6361 do MT5, até o Wine 10.2 dispara o erro
  no terminal e no MetaEditor. Use staging/devel **≥ 11.6**.
- **Compilar pela linha de comando**: o caminho em `/compile:` não pode ter
  espaços — o Wine põe aspas em volta do argumento inteiro
  (`"/compile:...MACD Sample.mq5"`) e o MetaEditor ignora a opção.

## Licença

Os scripts e arquivos de configuração deste repositório estão sob a
[licença MIT](LICENSE). O MetaTrader 5, o MetaEditor, o `mt5setup.exe` e o
ícone `icon.png` são da MetaQuotes Ltd. e não estão cobertos por essa licença.
