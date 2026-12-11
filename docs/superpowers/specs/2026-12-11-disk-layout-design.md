# Раскладка дисков Ivant-main

## Зачем

Часто собираю Rust и nix, кручу много харнесов (Claude Code, codex, jcode, opencode,
multica, .harness). Диски надо разделить по ролям, чтобы быстрая работа шла на NVMe,
холодные данные лежали на большом медленном диске, а корень не забивался и не тормозил.

## Роли

| Диск | Железо | Роль |
|---|---|---|
| root `/` (sdb3, 88G) | Kingston A400 SATA, без DRAM, тормозит при заполнении | Только система: `/`, `/nix`, `/boot` |
| storage `/mnt/storage` (nvme0n1p2, 98G) | Samsung NVMe | Всё, где важна скорость: home, сборки, `/tmp`, docker, проекты |
| archive `/mnt/archive` (sda3, 150G) | Crucial BX500 SATA | Холодное основное хранилище: медиа, загрузки, профили браузеров, записи |

## Решения

- **Разметку не трогаем.** Windows и NTFS-разделы (sdb2, sda2, nvme0n1p1) остаются.
  Поэтому `/nix/store` остаётся на A400.
- **Весь home на storage.** `/mnt/storage/home/vxwwx` монтируется bind mount'ом на
  `/home/vxwwx`, так что пути не меняются. Так все харнесы, кэши (`~/.cache`, `~/.cargo`,
  `~/.rustup`), `.config`/`.local` и репозитории в `~` (включая `~/nix-new` и
  `~/.harness/worktrees`) оказываются на NVMe без отдельных правил.
  - Ни у storage, ни у bind-а home нет `nofail`: если NVMe не смонтировался, загрузка
    останавливается, а не тихо пишет home на root. Выбрано сознательно.
- **Холодное лежит на archive, в home — ссылки.** Ссылки объявлены в home-manager
  (`mkOutOfStoreSymlink`), а не созданы руками:
  - уже на archive, оставляем: `.mozilla`, `.Octo Browser`, `.thunderbird`, `minecraft`,
    `multica_workspaces_desktop-api.multica.ai`, `.local/share/AyuGramDesktop`,
    `.config/dolphin_anty`, `.config/adspower_global`;
  - переносим на archive: `Downloads`, `Videos`, `Pictures`, `Documents`, `Meetings`;
  - **возвращаем с archive в home (на storage)**: `.cargo` (кэш, 1.3G),
    `.local/share/opencode` (харнес, 3.5G) и `.harness/cargo-target` (сборки харнеса).
- **`/tmp` → storage** (bind `/mnt/storage/tmp`, сейчас лежит на archive).
- **Каталог сборок nix (`build-dir`) → `/mnt/storage/nix-builds`** (сейчас на archive).
  Это главное ускорение nix без переразметки.
- **Лимит cargo-target снижаем с 20G до 10G.** Rust собирается через nix, а итерации
  идут через Relax.
- Docker остаётся в `/mnt/storage/docker`. Проекты в `/mnt/storage/*` остаются на месте.

## Бюджет storage (98G)

home ~15G + cargo-target ≤10G + проекты/worktrees/docker/игры ~25G + временные сборки
nix (на время сборки, до ~15G) → остаётся ~30G запаса. Место держат существующие чистки:
cargo-target-trim, docker autoPrune и удаление build-dir самим nix после сборки.

## Миграция (разово, руками через sudo)

Скрипт `disk-migrate` (пакет `.#disk-migrate`, после перезагрузки есть и в системе):

1. `disk-migrate home` — из TTY-сессии, **до** `nixos-rebuild boot`. Скрипт останавливает
   user-сервисы и остальные сессии и щадит только свою цепочку процессов (shell, sudo).
   Потом `rsync -aHAX` home → storage, холодные папки сливает в archive (без удаления),
   `backFromArchive` превращает в настоящие каталоги и пишет маркер
   `/mnt/storage/home/vxwwx/.disk-migrate-done`.
2. `nixos-rebuild boot` + перезагрузка. Проверка перед сменой поколения
   (`system.preSwitchChecks.disk-layout-home`) не даст сделать `boot` без маркера и
   запретит `switch`/`test`, пока home не стал bind-ом.
3. `disk-migrate cleanup`: проверяет, что home смонтирован со storage, удаляет старую копию
   home с root (смотрит на неё через bind самого `/`) и archive-копии `backFromArchive`.
   Если в старом home что-то изменилось после копирования (кроме `.zsh_history`), покажет
   эти файлы и потребует `--force`.

До шага 3 всё откатывается: убрать bind из конфига, и старый home на root на месте.

### Runbook (точные команды)

Порядок важен: копия home на storage должна появиться **до** перезагрузки в новый
конфиг, иначе bind не смонтируется и загрузка остановится.

1. Сохранить работу и выйти из niri.
2. Ctrl+Alt+F3, войти под `vxwwx`, затем:
   ```bash
   cd /
   sudo -H nix run /home/vxwwx/nix-new#disk-migrate -- home
   ```
   Скрипт остановит user-сервисы (linger) и остальные сессии. Если останется любой
   процесс `vxwwx`, кроме этого shell, он его покажет и откажется работать. В этой TTY
   больше ничего не запускать (tmux, niri, фоновые задачи).
3. ```bash
   sudo nixos-rebuild boot --flake /home/vxwwx/nix-new#Ivant-main
   sudo reboot
   ```
   Не `switch`.
4. После загрузки проверить:
   ```bash
   findmnt /home/vxwwx   # SOURCE /dev/nvme0n1p2[/home/vxwwx]
   findmnt /tmp          # SOURCE /dev/nvme0n1p2[/tmp]
   ls -l ~/Downloads     # ссылка на /mnt/archive/home/Downloads
   ```
5. Когда всё на месте:
   ```bash
   sudo disk-migrate cleanup
   sudo rm -rf /mnt/archive/tmp /mnt/archive/nix-builds   # старые /tmp и build-dir
   ```

Если загрузка всё же остановилась: в меню загрузки выбрать предыдущее поколение.

Откат до шага 5: убрать `fileSystems."/home/vxwwx"` из `storage.nix`, выполнить
`nixos-rebuild boot` и перезагрузиться. Старый home на root цел. Повторный
`disk-migrate home` после отката просто заново синхронизирует storage со старым home.

## Не делаем

- Не переразмечаем диски и не переносим `/nix/store`.
- Не ставим sccache и не делаем многоуровневых кэшей.
- Не трогаем проекты, которые уже лежат в `/mnt/storage`.

## На усмотрение исполнителя

Модуль: `hosts/Ivant-main/storage.nix` (монтирования, build-dir, tmp) и модуль ссылок
home-manager. Как устроен скрипт миграции внутри и какие у него проверки — решает
исполнитель.
