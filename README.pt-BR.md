# OmaReach

[English](README.md)

![Preview do plugin OmaReach](preview.png)

**OmaReach** é um plugin de widget da barra do Omarchy para gerenciar serviços de acesso remoto no seu PC. Ele oferece um dashboard rápido, controles de serviços, configuração de autostart e logs ao vivo para ferramentas comuns de acesso remoto.

- **ID do plugin:** `omareach`
- **Tipo:** `bar-widget`
- **Categoria:** Tools
- **Seção padrão:** right
- **Autor:** [fbnmtz](https://github.com/fbnmtz)

## Recursos

- **Aba Painel (Dashboard)**: resumo de serviços ativos, lista colapsável e estatísticas por serviço.
- **Aba Serviços**: instalar, toggle iniciar/parar, toggle autostart, ações de setup/configuração, remover/abrir quando aplicável.
- **Aba Logs**: visualizador de logs por serviço (journalctl), destaque por cores para linhas importantes e botão "Abrir log completo" em terminal flutuante externo.
- **Atualização automática**: dashboard atualiza a cada 3s enquanto aberto; caso contrário, a cada 60s.
- **Padrões seguros**: configuração do VNC inicia em localhost (`127.0.0.1:5900`) até você alterar explicitamente.
- **Ações nativas do Omarchy**: usa comandos Omarchy quando disponíveis (`omarchy setup/remove security sshd`, `omarchy install service tailscale`, `omarchy pkg ...`).

## Serviços Suportados

| Serviço | Backend | Status/Controle | Observações |
|---|---|---:|---|
| SSH | `sshd.service` | Completo | Setup/remoção via comandos de segurança do Omarchy |
| Tailscale | `tailscaled.service` | Completo | Instalação via Omarchy, abrir admin, toggle de autostart |
| VNC | `wayvnc` (serviço de usuário/transiente) | MVP+ | Bom para Wayland/Hyprland; config em `~/.config/wayvnc/config` |
| RDP | `xrdp` (AUR) | Experimental | Limitado no Hyprland/Wayland; prefira VNC/RustDesk |
| RustDesk | app/serviço `rustdesk` | MVP | Start/stop orientado ao app; autostart best-effort |

## Requisitos

- Omarchy com shell baseado em Quickshell e Hyprland.
- `bash`, `systemctl`, `journalctl`, `ss`, `pgrep`, `awk`, `sed`, `date`.
- Opcionais, dependendo do serviço: `openssh`, `tailscale`, `wayvnc`, `xrdp` (AUR), `rustdesk`.
- Comandos Omarchy no `PATH`: `omarchy`, `omarchy-shell`, `omarchy-launch-floating-terminal-with-presentation`, `omarchy pkg`, `omarchy pkg aur`.

## Instalação

### A partir de um repositório Git (recomendado para marketplace/publicação)

```bash
omarchy plugin add https://github.com/<owner>/<repo>.git --enable
```

Ou manualmente:

```bash
git clone https://github.com/<owner>/<repo>.git ~/.config/omarchy/plugins/omareach
omarchy-shell shell rescanPlugins
omarchy plugin enable omareach --section right
```

Validar o plugin:

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
```

## Desinstalação

Usando Omarchy:

```bash
omarchy plugin remove omareach
```

Ou desabilitar primeiro e depois remover:

```bash
omarchy plugin disable omareach
omarchy plugin remove omareach
```

Remoção manual:

```bash
rm -rf ~/.config/omarchy/plugins/omareach
omarchy-shell shell reloadPlugins
```

> Limpeza opcional: este plugin pode criar/usar `~/.config/wayvnc/config` para configuração do VNC. Remova-o apenas se não precisar mais.

## Uso

- **Clique esquerdo** no ícone da barra: abre/fecha o popup.
- **Clique direito** no ícone da barra: atualiza status/estatísticas.
- Adicionar à barra manualmente, se necessário:

```bash
omarchy bar put omareach --section right
```

Recarregar após alterações locais:

```bash
omarchy-shell shell reloadPlugins
```

## Abas

### Painel (Dashboard)

- Card colapsável de **Serviços ativos**.
- Painel de estatísticas por serviço:
  - **Tempo ativo**: tempo decorrido (ex.: `1h40m20s`); ao passar o mouse, mostra a data de início em `YYYY/MM/DD - HH:MM:SS`.
  - **Conexões ativas**: melhor esforço (ex.: conexões estabelecidas na porta 22 do SSH, peers online do Tailscale).
  - **Conexões totais**: melhor esforço (ex.: entradas "Accepted" do SSH no journal).
  - **Info**: porta/IP/PID quando disponível.
- Toggle rápido de iniciar/parar (ou Instalar quando ausente).

### Serviços

- Controles por serviço:
  - **Toggle Iniciar/Parar** (ToggleSwitch).
  - **Toggle Iniciar automaticamente** (autostart).
  - **Configurar/Setup**: configuração específica do serviço.
  - **Remover/Abrir**: quando aplicável.
- Notas/caveats exibidos no próprio item (ex.: RDP limitado no Hyprland/Wayland).

### Logs

- Seletor de logs por serviço.
- Últimas ~80 linhas do journal com destaque por cores:
  - vermelho: `error`, `failed`, `fatal`, `critical`
  - amarelo: `warn`
  - verde: `start`, `active`, `listening`, `connected`
  - neutro: demais linhas
- Botão **Abrir log completo** abre o log completo do serviço em terminal flutuante (`journalctl ... | less +G`).
- O texto do log é renderizado como texto simples por segurança.

## Scripts

Todos os scripts auxiliares ficam em `scripts/`:

```text
scripts/
  check.sh               # JSON de status (instalado/habilitado/ativo)
  stats.sh               # JSON de estatísticas (uptime/conexões/info)
  ssh-install.sh
  ssh-setup.sh
  ssh-remove.sh
  tailscale-install.sh
  tailscale-config.sh
  vnc-install.sh
  vnc-config.sh          # cria/edita ~/.config/wayvnc/config
  rdp-install.sh         # instala xrdp via AUR
  rdp-config.sh
  rustdesk-install.sh
  rustdesk-config.sh
  README.md
```

## Estrutura de Arquivos

```text
omareach/
  manifest.json
  BarWidget.qml
  README.md
  README.pt-BR.md
  i18n/
    en.json
    pt-BR.json
  scripts/
    ...
```

## Notas de Configuração

### VNC (wayvnc)

- Arquivo de config: `~/.config/wayvnc/config`
- Padrão criado pelo plugin/script:
  ```ini
  address=127.0.0.1
  port=5900
  enable_auth=false
  ```
- Para acesso remoto, altere `address` para `0.0.0.0` ou IP do Tailscale e configure autenticação conforme necessário.
- Prefira Tailscale/túnel SSH para exposição segura.

### RDP (xrdp)

- `xrdp` é instalado via AUR e é **experimental/limitado no Hyprland/Wayland**.
- Para acesso gráfico remoto no Wayland, prefira VNC (wayvnc) ou RustDesk.

## Segurança e Permissões

- O plugin roda dentro do shell Omarchy (contexto de plugin QML).
- Ações privilegiadas usam `pkexec` com motivo quando apropriado.
- Saídas de logs/comandos são renderizadas como texto simples.
- O VNC inicia com padrão apenas localhost para configuração inicial mais segura.
- Revise os scripts antes de habilitar em sistemas sensíveis.

## Solução de Problemas

- **Plugin não aparece:** execute `omarchy-shell shell reloadPlugins` e `omarchy bar put omareach --section right`.
- **Sem logs exibidos:** o usuário pode não ter permissão para ler entradas do journal do sistema; verifique permissões/grupos do `journalctl`.
- **Falha ao instalar xrdp:** verifique se a AUR está acessível (`yay`/helper AUR configurado) e use `omarchy pkg aur add xrdp`.
- **VNC não acessível remotamente:** verifique bind address em `~/.config/wayvnc/config`, firewall e rota/rede Tailscale.

## Desenvolvimento

```bash
omarchy plugin validate ~/.config/omarchy/plugins/omareach
omarchy agent look plugin ~/.config/omarchy/plugins/omareach
omarchy-shell shell reloadPlugins
```

## Licença

Adicione um arquivo `LICENSE` antes de publicar no marketplace (MIT é uma escolha comum para plugins Omarchy).
