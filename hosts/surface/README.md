# surface — Surface Laptop 4 (i7)

Второй хост этого флейка, рядом с `abyss`. Корневой `flake.nix` подхватывает его сам
(каждая папка в `hosts/`); ради него добавлены только inputs `nixos-hardware` и `disko`.
Модули (`modules/base`, `modules/apps`), рабочий стол (input `ashd`), оверлеи и пакеты общие с ПК, хост ПК не менялся.

| Файл | Что там |
|---|---|
| `vars.nix` | имя хоста, юзер, диск, размер свапа |
| `default.nix` | общие модули из `modules/`, NetworkManager, SSH по ключу, tailscale, docker |
| `surface.nix` | nixos-hardware `microsoft-surface-pro-intel` (iptsd, thermald, Intel CPU/GPU), VA-API |
| `disko.nix` | весь NVMe: ESP 1G + LUKS2 → btrfs (`@root @home @nix @log @swap`) |
| `power.nix` | UPower, power-profiles-daemon, крышка/кнопка → сон (suspend-then-hibernate), гибернация на 4–5 % |
| `face.nix` | вход по лицу: Howdy + ИК-камера Windows Hello (`face` в `vars.nix`) |
| `desktop.nix` | ashd как на ПК + тачпад (обёртка над общим конфигом niri), idle включён |
| `packages.nix` | набор с ПК без runpod-cli |
| `home-lan.nix` | домашняя сеть `192.168.77.0/24` откуда угодно: маршрут через tailscale роутера |
| `kernel.nix` | ядро linux-surface и модули клавиатуры в initrd, общие для системы и образа |
| `installer.nix` | установочный образ (`system.build.installerIso`) |

Отличия от ПК: нет lanzaboote (Surface UEFI не принимает свои ключи), нет RGB и
трёхдисковой раскладки, отключены `base/cleanup` и `base/build-priority` (они про
`/mnt/storage` и `/mnt/archive`), ноут засыпает, SSH только по ключу.

## Почему собирать на ПК

Ядро linux-surface собирается из исходников и в кэше его нет: на самом ноуте это около часа.
Поэтому система собирается на abyss и копируется на ноут: при установке через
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
cd ~/nixos-setup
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
cd ~/nixos-setup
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
камеры Howdy просто пропускает к паролю. LUKS и SSH только по паролю/ключу, а по SSH и при
закрытой крышке Howdy и сам отказывается.

Где лицо принимается (`face.nix`):

- **Экран блокировки**: всегда (подробности ниже).
- **`sudo` и polkit**: только пока пароль «свежий», как на телефоне. Пароль, принятый `sudo`
  или polkit, ставит метку `/run/face-fresh/<пользователь>`; пока ей меньше
  `face.passwordEverySeconds` из `vars.nix` (8 часов), достаточно лица. После перезагрузки
  метки нет (`/run` в памяти), поэтому первый `sudo` после загрузки и первый после срока
  спросят пароль. Заодно это значит, что в `nixos-rebuild --ask-sudo-password` пароль теперь
  должен быть верным.
- **Экран входа (greetd)**: пока выключено (`ashd.greeter.face.enable = false` в `face.nix`). Правила
  PAM исправлены и проверены в VM (`tests/greeter-pam.nix`); включить, когда новый экран входа
  поработает на ноуте с паролем. Когда включено: да, и сразу после загрузки. Аватар становится сканером, поле
  пароля всё это время работает. После загрузки скан начинается сам, один раз; после выхода
  из сессии ждёт клавишу; повтор по клику на аватар. Неверный пароль камеру не включает.
  Связка ключей GNOME после входа по лицу закрыта (PAM не видел пароля), первое приложение,
  которому она нужна, спросит пароль. Выключить: `ashd.greeter.face.enable = false` в
  `face.nix`.
- **tty (`login`)**: никогда, только пароль.

Камера на Laptop 4 обычная USB (UVC): `video0` цветная, `video2` ИК (проверено из установщика
на этом ноуте), в `vars.nix` она указана стабильным путём `by-path`.

ИК-подсветка загорается сама, `linux-enable-ir-emitter` не нужен (проверено 2026-12-17 в
тёмной комнате: `v4l2-ctl -d /dev/video2 --stream-mmap --stream-count=60`, кадры 480x480 GREY
60 к/с идут через один: тёмный со средней яркостью 0 и подсвеченный со средней 44–90, то есть
подсветка мигает в такт кадрам, как под Windows Hello). Тёмные кадры Howdy пропускает сам
(`dark_threshold`). `face.emitter` остаётся `false`.

Осталось записать лицо:

1. `sudo howdy add`: лучше пару раз (в очках и без, при разном свете).
2. `sudo howdy test`: серая ИК-картинка с рамкой вокруг лица.

На экране блокировки ashd лицо проверяется не сразу. Блокировка по таймеру простоя или
вручную (`ashd lock`, сигнал logind `Lock`) камеру не включает: экран ждёт ввода и пишет
«Press any key to unlock». Первая клавиша (любая), кнопка мыши или касание (не по кнопкам
питания внизу) запускают PAM-сессию, то есть Howdy; движение мыши и прокрутка не считаются.
После сна (открыли крышку, нажали питание) проверка начинается сама, достаточно посмотреть
на экран. Пока Howdy сканирует, видно «Looking for you…» и значок лица, а поле пароля под
ним работает как обычно: первая клавиша уже вводит пароль, а пароль, отправленный по Enter
до запроса pam_unix, придержится и уйдёт, когда тот спросит. Узнал: разблокировка. Не узнал
(скан шёл не меньше секунды): сам ashd-lock больше не пробует, камера выключена, ждёт
пароль; ещё одно сканирование даёт клик или касание по фону, Esc в пустом поле,
пробуждение или открытие крышки. Если Howdy отказался мгновенно (нет модели лица, крышка
закрыта), сразу пароль и без повторов, текст Howdy («There is no face model known») виден
в строке подсказки. Без Howdy в стеке (ПК) всё как раньше, только PAM начинает с первой
клавиши: поле, Enter, разблокировка.

### Проба Gaze

С 29.12.2026 `face.backend = "gaze"`: экран блокировки, `sudo` и polkit спрашивают Gaze,
Howdy выключен. Ниже описано, как шла проба, как менять режимы и как вернуть Howdy.

Howdy узнаёт редко (по журналу `pam_howdy` за 16–23.12.2026: 43 входа и 68 таймаутов), и в
новом месте лицо приходится записывать заново. На замену пробуется
[Gaze](https://github.com/GunduLabs/gaze): демон с загруженными моделями, цветная камера
вместе с ИК, проверка живости, шаблоны лица зашифрованы через TPM.

Пока `face.backend = "howdy"` (в `vars.nix`), Gaze только установлен рядом (`face.gaze`):
экран блокировки, `sudo` и polkit по-прежнему спрашивают Howdy, файлы `/etc/pam.d/*` те же.

1. `gaze doctor`: камеры, TPM, демон. Модели демон скачивает сам при первом запуске, в
   `/var/cache/gaze`.
2. `gaze add-face default`: записать лицо (обеими камерами). `gaze list-faces` должен
   показать `[RGB]` и `[IR]`.
3. `gaze test`: проверка без PAM, тем же кодом, что пойдёт в экран блокировки. Подробности
   попытки: `journalctl -u gazed`.
4. `hosts/surface/gaze-trial.sh <место>` (`desk`, `window`, `dark`, `bed`): 10 попыток
   подряд с результатом и временем каждой; всё пишется в `~/.local/state/gaze-trial.tsv`, а
   `gaze-trial.sh --summary` сводит таблицу по режимам и местам. Подделки (фото на телефоне,
   распечатка) записывать местом `spoof-phone`, `spoof-print`: там каждое `ok` это провал.

Режим меняется в `/etc/gaze/config.toml` (он редактируемый, из `face.nix` только засеян),
затем `sudo systemctl restart gazed`:

| Режим | Что поменять |
| --- | --- |
| обе камеры, в темноте хватит ИК | как есть: `[security] level = "high"` |
| только ИК | `[cameras] rgb = ""` |
| строго обе | `[security] level = "custom"`, `detector = "accurate"`, `recognizer = "accurate"`, `rgb_threshold = 0.5`, `ir_threshold = 0.5`, `hybrid_policy = "and"` |

`face.backend = "gaze"` переводит на Gaze экран блокировки, `sudo` и polkit (правило
«свежего пароля» остаётся; после лица для `sudo` Gaze просит Enter). Вернуть Howdy:
`backend = "howdy"`. Убрать Gaze совсем: `face.gaze = false` и
`sudo rm -rf /var/lib/gaze /var/cache/gaze /etc/gaze`.

## Обновления

С ПК (основной путь, ядро не пересобирается на ноуте):

```bash
nixos-rebuild switch --flake ~/nixos-setup#surface --target-host vxwwx@surface --sudo --ask-sudo-password
```

Inputs общие с ПК (`nix flake update` в корне обновляет оба хоста). Ядро linux-surface
пересобирается только при обновлении `nixpkgs` или `nixos-hardware`, так что
`nix flake update nixos-hardware` лучше делать на ПК и раскатывать оттуда.

На самом ноуте `rebuild` (алиас) тоже работает, если там склонирован `~/nixos-setup`.

## Проверка

Конфиг niri (общий + тачпад) проверяется `niri validate` форка при каждой сборке хоста
(`system.checks` в `desktop.nix`). Собрать без установки:

```bash
nix build ~/nixos-setup#nixosConfigurations.surface.config.system.build.toplevel
```

## Если что-то не так

- **Тачпад**: настройки в `desktop.nix` (`/etc/niri/laptop.kdl`). Ниша сама подхватывает
  изменения конфига.
- **Тачскрин/перо**: `systemctl status iptsd`.
- **Режимы питания**: `powerprofilesctl`, `surface profile get` (surface-control).
- **Батарея**: `sudo powertop`.
- **Сон**: у Laptop 4 только s2idle (около 0,4 Вт, 1 % в час). Крышка и кнопка питания
  усыпляют через suspend-then-hibernate: когда во сне останется 5 %, systemd сам уйдёт в
  гибернацию. На 5 % шелл показывает карточку и через минуту тоже гибернирует; на 4 % это
  делает UPower. После гибернации ноут включается кнопкой питания и спрашивает пароль диска.
  Проверить гибернацию: `systemctl hibernate`. Своп-файл 8 ГиБ (`vars.nix`); если памяти
  занято больше, logind откажет и будет обычный сон.
- **Чем будится**: кнопкой питания и открытием крышки. Крышку будит `lid-wake.nix`: штатный
  драйвер `surface_gpe` не знает эту модель (Intel 15", SKU `Surface_Laptop_4_1978:1979`), поэтому
  он же собирается отдельно с добавленной строкой (`lsmod | grep surface_gpe_sl4`). Клавиатура и
  тачпад не будят: они висят на контроллере Surface, и включение ему пробуждения
  (`/sys/bus/serial/devices/serial0-0/power/wakeup`) проверено 2026-12-17 — не помогает.
- **Греетер не появился**: Ctrl+Alt+F2, поставить `ashd.greeter.kind = "tuigreet"` в `desktop.nix`.
