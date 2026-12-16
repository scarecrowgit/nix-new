# surface — Surface Laptop 4 (i7)

Второй хост этого флейка, рядом с `Ivant-main`. Корневой `flake.nix` подхватывает его сам
(каждая папка в `hosts/`); ради него добавлены только inputs `nixos-hardware` и `disko`.
Модули (`modules/base`, `apps`, `desktop`), оверлеи и пакеты общие с ПК, хост ПК не менялся.

| Файл | Что там |
|---|---|
| `vars.nix` | имя хоста, юзер, диск, размер свапа |
| `default.nix` | общие модули из `modules/`, NetworkManager, SSH по ключу, tailscale, docker |
| `surface.nix` | nixos-hardware `microsoft-surface-pro-intel` (iptsd, thermald, Intel CPU/GPU), VA-API |
| `disko.nix` | весь NVMe: ESP 1G + LUKS2 → btrfs (`@root @home @nix @log @swap`) |
| `power.nix` | UPower, power-profiles-daemon, крышка/кнопка → suspend |
| `face.nix` | вход по лицу: Howdy + ИК-камера Windows Hello (`face` в `vars.nix`) |
| `desktop.nix` | ashd как на ПК + тачпад (обёртка над общим конфигом niri), idle включён |
| `packages.nix` | набор с ПК без runpod-cli |
| `kernel.nix` | ядро linux-surface и модули клавиатуры в initrd, общие для системы и образа |
| `installer.nix` | установочный образ (`system.build.installerIso`) |

Отличия от ПК: нет lanzaboote (Surface UEFI не принимает свои ключи), нет RGB и
трёхдисковой раскладки, отключены `base/cleanup` и `base/build-priority` (они про
`/mnt/storage` и `/mnt/archive`), ноут засыпает, SSH только по ключу.

## Почему собирать на ПК

Ядро linux-surface собирается из исходников и в кэше его нет: на самом ноуте это около часа.
Поэтому система собирается на Ivant-main и копируется на ноут: при установке через
nixos-anywhere, потом через `nixos-rebuild --target-host`.

## Установка

Ставится со своего образа (`installer.nix`): тот же minimal ISO, но на ядре linux-surface
(встроенная клавиатура и тачпад работают сразу), и root в нём уже пускает ключ ПК по SSH.
Всё тяжёлое делает ПК через nixos-anywhere, от ноута нужны только Wi-Fi и IP.

### 0. Пока ноут ещё на Windows

Прошивку Surface (UEFI, SSD, клавиатура) обновляют только через Windows Update, а установка
сотрёт весь NVMe вместе с Windows. Сначала прогнать все обновления в Windows.

### 1. Образ на флешку (ПК)

```bash
cd ~/nix-new
nix build .#nixosConfigurations.surface.config.system.build.installerIso -o result-iso
lsblk   # найти флешку, например /dev/sdX: всё на ней будет стёрто
sudo dd if=result-iso/iso/surface-installer.iso of=/dev/sdX bs=4M status=progress conv=fsync
```

Ядро уже собрано и лежит в сторе ПК, так что сборка образа занимает минуты. Если ядро успели
удалить сборкой мусора, первая сборка займёт около часа.

### 2. На ноуте

1. Surface UEFI: на выключенном ноуте зажать клавишу увеличения громкости, нажать Power и
   держать громкость до появления меню UEFI. Надёжнее из Windows: Параметры → Восстановление →
   Особые варианты загрузки → Устранение неполадок → Параметры встроенного ПО UEFI.
   Там **Security → Secure Boot → Disabled** и **Boot configuration** → USB первым.
2. Загрузиться с флешки.
3. Wi-Fi: `nmtui`, потом `ip -4 a` и запомнить IP. Подсказка висит над приглашением входа.
4. `lsblk`: убедиться, что диск называется `nvme0n1`. Если нет, поменять `disk` в `vars.nix`.

### 3. Установка с ПК

```bash
cd ~/nix-new
read -rs LUKS && printf %s "$LUKS" > /tmp/secret.key && unset LUKS   # пароль диска
nix run github:nix-community/nixos-anywhere -- \
  --flake .#surface \
  --target-host root@<IP-ноута> \
  --generate-hardware-config nixos-generate-config ./hosts/surface/hardware-configuration.nix \
  --disk-encryption-keys /tmp/secret.key /tmp/secret.key \
  --build-on local
rm /tmp/secret.key
git commit --only hosts/surface/hardware-configuration.nix -m "surface: hardware-configuration from the laptop"
```

nixos-anywhere разметит диск (**NVMe будет стёрт**), запишет настоящий
`hardware-configuration.nix` с ноута, соберёт систему на ПК, скопирует её и перезагрузит ноут.

### 4. Первая загрузка

1. Пароль LUKS вводится с родной клавиатуры (драйверы Surface Aggregator в initrd). Если
   клавиши не реагируют, подойдёт USB-клавиатура, а мне нужно написать, что не завелось.
2. Вход: `vxwwx` / `surface`, сразу `passwd`.
3. `sudo tailscale up --ssh`.

## Вход по лицу (ИК-камера)

Howdy стоит как `sufficient`: лицо пускает, пароль работает всегда. Без модели лица или
камеры Howdy просто пропускает к паролю. Где включён: греетер и вход на tty (`login`),
экран блокировки, `sudo`, polkit. LUKS и SSH только по паролю/ключу, а по SSH и при закрытой
крышке Howdy и сам отказывается.

Камера на Laptop 4 обычная USB (UVC): `video0` цветная, `video2` ИК (проверено из установщика
на этом ноуте), в `vars.nix` она указана стабильным путём `by-path`. Загорается ли ИК-подсветка
сама, станет ясно после установки:

1. `sudo howdy test`: должна быть серая ИК-картинка.
2. Если картинка тёмная и подсветка не мигает:
   `sudo linux-enable-ir-emitter configure`, потом `face.emitter = true` в `vars.nix`
   и пересобрать (сервис повторяет настройку при загрузке и после сна).
3. `sudo howdy add`: записать лицо, лучше пару раз (в очках и без, при разном свете).

На экране блокировки ashd лицо проверяется только после Enter с каким-нибудь набранным
символом: ashd-lock собирает пароль до вызова PAM и пустой не отправляет. Чтобы срабатывало
без ввода, нужна правка ashd-lock (`ashd/crates/ashd-lock`). В греетере и в sudo лицо проверяется сразу.

## Обновления

С ПК (основной путь, ядро не пересобирается на ноуте):

```bash
nixos-rebuild switch --flake ~/nix-new#surface --target-host vxwwx@surface --sudo --ask-sudo-password
```

Inputs общие с ПК (`nix flake update` в корне обновляет оба хоста). Ядро linux-surface
пересобирается только при обновлении `nixpkgs` или `nixos-hardware`, так что
`nix flake update nixos-hardware` лучше делать на ПК и раскатывать оттуда.

На самом ноуте `rebuild` (алиас) тоже работает, если там склонирован `~/nix-new`.

## Проверка

Конфиг niri (общий + тачпад) проверяется `niri validate` форка при каждой сборке хоста
(`system.checks` в `desktop.nix`). Собрать без установки:

```bash
nix build ~/nix-new#nixosConfigurations.surface.config.system.build.toplevel
```

## Если что-то не так

- **Тачпад**: настройки в `desktop.nix` (`/etc/niri/laptop.kdl`). Ниша сама подхватывает
  изменения конфига.
- **Тачскрин/перо**: `systemctl status iptsd`.
- **Режимы питания**: `powerprofilesctl`, `surface profile get` (surface-control).
- **Батарея**: `sudo powertop`.
- **Сон**: у Laptop 4 только s2idle; если просыпается в сумке, стоит смотреть
  `cat /proc/acpi/wakeup` и `journalctl -b -1 -u systemd-suspend`.
- **Греетер не появился**: Ctrl+Alt+F2, поставить `ashd.greeter.kind = "tuigreet"` в `desktop.nix`.
