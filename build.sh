#!/usr/bin/env bash
# Constrói a ISO do Menta OS (Xfce, ao vivo + instalável, BIOS e UEFI).
#
# Requisitos: Ubuntu 24.04 ou Linux Mint 22 (64 bits), root, ~25 GB livres, internet.
# Uso:        sudo ./build.sh            (constrói tudo)
#             sudo ./build.sh clean      (apaga a pasta de trabalho)
# Variáveis:  WORK=/caminho  MIRROR=http://...  COMP=xz|zstd  SUITE=noble
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$HERE/work}"
CHROOT="$WORK/chroot"
IMAGE="$WORK/image"
SUITE="${SUITE:-noble}"
MIRROR="${MIRROR:-http://archive.ubuntu.com/ubuntu}"
COMP="${COMP:-xz}"
ISO="${ISO:-$HERE/menta-os-1.0-amd64.iso}"
LABEL="MENTA_OS"

log(){ printf '\n\033[1;32m==> %s\033[0m\n' "$*"; }
die(){ printf '\033[1;31mErro: %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "rode como root: sudo ./build.sh"

umount_chroot(){
  for m in dev/pts dev proc sys run; do
    mountpoint -q "$CHROOT/$m" && umount -lf "$CHROOT/$m" || true
  done
}
trap umount_chroot EXIT

if [ "${1:-}" = clean ]; then umount_chroot; rm -rf "$WORK"; log "Pasta de trabalho apagada"; exit 0; fi

# Repassa o proxy da máquina, se houver
PROXY_ENV=(); for v in http_proxy https_proxy HTTP_PROXY HTTPS_PROXY no_proxy; do [ -n "${!v:-}" ] && PROXY_ENV+=("$v=${!v}"); done
in_chroot(){ chroot "$CHROOT" /usr/bin/env -i HOME=/root LANG=C.UTF-8 DEBIAN_FRONTEND=noninteractive \
  PATH=/usr/sbin:/usr/bin:/sbin:/bin "${PROXY_ENV[@]}" /bin/bash -c "$*"; }

# ---------------------------------------------------------------- 1. ferramentas
log "1/7 Instalando ferramentas de construção no sistema"
apt-get update -qq
apt-get install -y -qq debootstrap squashfs-tools xorriso grub-pc-bin grub-efi-amd64-bin \
  mtools dosfstools python3 >/dev/null

# ---------------------------------------------------------------- 2. sistema base
if [ ! -e "$CHROOT/.base-ok" ]; then
  log "2/7 Baixando o sistema base ($SUITE)"
  rm -rf "$CHROOT"; mkdir -p "$CHROOT"
  debootstrap --arch=amd64 --components=main,restricted,universe,multiverse "$SUITE" "$CHROOT" "$MIRROR"
  touch "$CHROOT/.base-ok"
else
  log "2/7 Sistema base já existe, pulando"
fi

mount --bind /dev "$CHROOT/dev"; mount --bind /dev/pts "$CHROOT/dev/pts"
mount -t proc proc "$CHROOT/proc"; mount -t sysfs sys "$CHROOT/sys"; mount -t tmpfs run "$CHROOT/run"
# DNS temporário dentro do sistema em construção (o link original volta no fim)
if [ -L "$CHROOT/etc/resolv.conf" ] && [ ! -e "$CHROOT/etc/resolv.conf.menta" ]; then mv "$CHROOT/etc/resolv.conf" "$CHROOT/etc/resolv.conf.menta"; fi
rm -f "$CHROOT/etc/resolv.conf"
cat /etc/resolv.conf > "$CHROOT/etc/resolv.conf" 2>/dev/null || echo "nameserver 1.1.1.1" > "$CHROOT/etc/resolv.conf"

# ---------------------------------------------------------------- 3. pacotes
log "3/7 Instalando a área de trabalho e os aplicativos"
if [ ! -e "$CHROOT/.pkgs-ok" ]; then
  cat > "$CHROOT/etc/apt/sources.list.d/ubuntu.sources" <<EOF
Types: deb
URIs: $MIRROR
Suites: $SUITE $SUITE-updates $SUITE-backports
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg

Types: deb
URIs: http://security.ubuntu.com/ubuntu
Suites: $SUITE-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
  rm -f "$CHROOT/etc/apt/sources.list"
  # Sem snaps: o Menta usa só pacotes .deb
  cat > "$CHROOT/etc/apt/preferences.d/no-snap" <<'EOF'
Package: snapd
Pin: release a=*
Pin-Priority: -10
EOF
  printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"; chmod +x "$CHROOT/usr/sbin/policy-rc.d"
  echo menta > "$CHROOT/etc/hostname"
  in_chroot "dpkg --add-architecture i386"   # para o wine32 (programas .exe de 32 bits)
  PKGS="$(grep -v '^\s*#' "$HERE/packages.txt" | xargs)"
  in_chroot "apt-get update -qq && apt-get -y -qq upgrade && \
    echo 'keyboard-configuration keyboard-configuration/layoutcode string br' | debconf-set-selections && \
    apt-get install -y --no-install-recommends $PKGS"
  touch "$CHROOT/.pkgs-ok"
else
  # Construção repetida: só instala o que foi acrescentado ao packages.txt
  printf '#!/bin/sh\nexit 101\n' > "$CHROOT/usr/sbin/policy-rc.d"; chmod +x "$CHROOT/usr/sbin/policy-rc.d"
  in_chroot "dpkg --add-architecture i386"   # para o wine32 (programas .exe de 32 bits)
  PKGS="$(grep -v '^\s*#' "$HERE/packages.txt" | xargs)"
  in_chroot "apt-get update -qq && apt-get install -y --no-install-recommends $PKGS"
fi

# ---------------------------------------------------------------- 4. visual e ajustes
log "4/7 Aplicando o visual do Menta OS"
cp -a "$HERE/overlay/." "$CHROOT/"
python3 "$HERE/tools/make-wallpapers.py" "$CHROOT/usr/share/backgrounds/menta" 1920 1080
python3 "$HERE/tools/make-logo.py" "$CHROOT/etc/calamares/branding/menta/logo.png" 256
cp "$CHROOT/usr/share/backgrounds/menta/aurora.png" "$CHROOT/etc/calamares/branding/menta/welcome.png"
mkdir -p "$CHROOT/usr/share/pixmaps"
cp "$CHROOT/etc/calamares/branding/menta/logo.png" "$CHROOT/usr/share/pixmaps/menta-logo.png"
python3 "$HERE/tools/make-logo.py" "$CHROOT/usr/share/pixmaps/menta-logo-128.png" 128
mkdir -p "$CHROOT/usr/share/icons/hicolor/128x128/apps" "$CHROOT/usr/share/icons/hicolor/48x48/apps"
cp "$CHROOT/usr/share/pixmaps/menta-logo-128.png" "$CHROOT/usr/share/icons/hicolor/128x128/apps/menta-logo.png"
python3 "$HERE/tools/make-logo.py" "$CHROOT/usr/share/icons/hicolor/48x48/apps/menta-logo.png" 48
in_chroot "
  set -e
  glib-compile-schemas /usr/share/glib-2.0/schemas
  gtk-update-icon-cache -f /usr/share/icons/hicolor >/dev/null 2>&1 || true
  update-desktop-database -q /usr/share/applications 2>/dev/null || true
  # Os fundos padrão do Xfce passam a mostrar o fundo do Menta (vale para qualquer monitor)
  for f in xfce-shapes.svg xfce-verticals.png xfce-blue.jpg xfce-teal.jpg; do
    [ -e /usr/share/backgrounds/xfce/\$f ] || continue
    dpkg-divert --quiet --local --rename --add /usr/share/backgrounds/xfce/\$f
    ln -sf /usr/share/backgrounds/menta/aurora.png /usr/share/backgrounds/xfce/\$f
  done
  sed -i 's/^# *pt_BR.UTF-8/pt_BR.UTF-8/' /etc/locale.gen; locale-gen pt_BR.UTF-8 >/dev/null
  update-locale LANG=pt_BR.UTF-8 LANGUAGE=pt_BR:pt:en
  cat > /etc/default/keyboard <<'K'
XKBMODEL=\"pc105\"
XKBLAYOUT=\"br\"
XKBVARIANT=\"\"
XKBOPTIONS=\"\"
BACKSPACE=\"guess\"
K
  ln -sf /usr/share/zoneinfo/America/Sao_Paulo /etc/localtime; echo America/Sao_Paulo > /etc/timezone
  # Identidade do sistema (mantém ID=ubuntu para compatibilidade com o apt e o casper)
  sed -i -e 's/^PRETTY_NAME=.*/PRETTY_NAME=\"Menta OS 1.0 (Folha)\"/' -e 's/^NAME=.*/NAME=\"Menta OS\"/' /usr/lib/os-release
  printf 'Menta OS 1.0 \\\\n \\\\l\n\n' > /etc/issue
  # Esconde apps duplicados ou técnicos do menu
  for d in display-im6.q16 debian-uxterm debian-xterm; do
    [ -f /usr/share/applications/\$d.desktop ] && echo NoDisplay=true >> /usr/share/applications/\$d.desktop || true
  done
  # Tela de boot animada com o logo do Menta
  if [ -d /usr/share/plymouth/themes/spinner ]; then
    rm -rf /usr/share/plymouth/themes/menta
    cp -a /usr/share/plymouth/themes/spinner /usr/share/plymouth/themes/menta
    mv /usr/share/plymouth/themes/menta/spinner.plymouth /usr/share/plymouth/themes/menta/menta.plymouth
    sed -i -e '/^Name\\[/d' -e 's/^Name=.*/Name=Menta/' -e 's#^ImageDir=.*#ImageDir=/usr/share/plymouth/themes/menta#' \\
      -e 's/^Description=.*/Description=Tela de inicializacao do Menta OS/' \\
      -e 's/^WatermarkVerticalAlignment=.*/WatermarkVerticalAlignment=.45/' -e 's/^VerticalAlignment=.*/VerticalAlignment=.72/' \\
      /usr/share/plymouth/themes/menta/menta.plymouth
    cp /usr/share/pixmaps/menta-logo-128.png /usr/share/plymouth/themes/menta/watermark.png
    update-alternatives --install /usr/share/plymouth/themes/default.plymouth default.plymouth /usr/share/plymouth/themes/menta/menta.plymouth 200 >/dev/null
    update-alternatives --set default.plymouth /usr/share/plymouth/themes/menta/menta.plymouth
    update-initramfs -u -k all >/dev/null 2>&1
  fi
  systemctl enable NetworkManager lightdm >/dev/null 2>&1 || true
  rm -f /usr/sbin/policy-rc.d
  apt-get -y -qq autoremove; apt-get -qq clean
  rm -rf /tmp/* /var/lib/apt/lists/* /var/log/*.log /root/.bash_history
  truncate -s 0 /etc/machine-id
"
ls "$CHROOT/usr/share/themes" | grep -q '^Orchis-Green$' || die "tema Orchis-Green não encontrado"

# ---------------------------------------------------------------- 5. imagem ao vivo
log "5/7 Montando a imagem ao vivo"
umount_chroot
if [ -L "$CHROOT/etc/resolv.conf.menta" ]; then rm -f "$CHROOT/etc/resolv.conf"; mv "$CHROOT/etc/resolv.conf.menta" "$CHROOT/etc/resolv.conf"; fi
rm -rf "$IMAGE"; mkdir -p "$IMAGE"/{casper,boot/grub,.disk}
KVER="$(ls "$CHROOT"/boot/vmlinuz-* | sort -V | tail -1)"; KVER="${KVER##*/vmlinuz-}"
cp "$CHROOT/boot/vmlinuz-$KVER" "$IMAGE/casper/vmlinuz"
cp "$CHROOT/boot/initrd.img-$KVER" "$IMAGE/casper/initrd"
chroot "$CHROOT" dpkg-query -W --showformat='${Package} ${Version}\n' > "$IMAGE/casper/filesystem.manifest"
grep -E '^(casper|calamares|discover|laptop-detect|os-prober)( |$)' -v "$IMAGE/casper/filesystem.manifest" > "$IMAGE/casper/filesystem.manifest-desktop" || true
printf 'casper\ncalamares\n' > "$IMAGE/casper/filesystem.manifest-remove"
echo "Menta OS 1.0 \"Folha\" - amd64 ($(date +%Y%m%d))" > "$IMAGE/.disk/info"
touch "$IMAGE/menta-os"

log "6/7 Comprimindo o sistema ($COMP) — esta é a etapa mais demorada"
rm -f "$IMAGE/casper/filesystem.squashfs"
if [ "$COMP" = zstd ]; then CARGS=(-comp zstd -Xcompression-level 19); else CARGS=(-comp xz -Xbcj x86 -b 1M); fi
mksquashfs "$CHROOT" "$IMAGE/casper/filesystem.squashfs" -noappend -no-progress "${CARGS[@]}" \
  -e "$CHROOT/.base-ok" -e "$CHROOT/.pkgs-ok" -e "$CHROOT/boot/efi" >/dev/null
du -sx --block-size=1 "$CHROOT" | cut -f1 > "$IMAGE/casper/filesystem.size"

# ---------------------------------------------------------------- 6. inicialização
cat > "$IMAGE/boot/grub/grub.cfg" <<'EOF'
set default=0
set timeout=5
set color_normal=white/black
set color_highlight=black/light-green
loadfont unicode
insmod all_video
insmod gfxterm
terminal_output gfxterm

menuentry "Experimentar ou instalar o Menta OS" {
  linux /casper/vmlinuz boot=casper locale=pt_BR.UTF-8 keyboard-layouts=br quiet splash ---
  initrd /casper/initrd
}
menuentry "Menta OS (modo de compatibilidade gráfica)" {
  linux /casper/vmlinuz boot=casper locale=pt_BR.UTF-8 keyboard-layouts=br nomodeset ---
  initrd /casper/initrd
}
menuentry "Menta OS (carregar tudo na memória RAM)" {
  linux /casper/vmlinuz boot=casper toram locale=pt_BR.UTF-8 keyboard-layouts=br quiet splash ---
  initrd /casper/initrd
}
menuentry "Reiniciar" { reboot }
menuentry "Desligar" { halt }
EOF

log "7/7 Gerando a ISO híbrida (BIOS + UEFI com Secure Boot, grava em pendrive)"
rm -f "$ISO"
# Marca para o GRUB achar o disco de instalação
mkdir -p "$IMAGE/.disk"
echo "Menta OS 1.0 (Folha) amd64" > "$IMAGE/.disk/info"
: > "$IMAGE/.disk/menta-os"
mkdir -p "$IMAGE/boot/grub/fonts"; cp /usr/share/grub/unicode.pf2 "$IMAGE/boot/grub/fonts/"

# BIOS: o GRUB normal, gerado aqui, com os módulos no próprio disco
rm -rf "$IMAGE/boot/grub/i386-pc"; mkdir -p "$IMAGE/boot/grub/i386-pc"
cp /usr/lib/grub/i386-pc/*.mod /usr/lib/grub/i386-pc/*.lst "$IMAGE/boot/grub/i386-pc/"
grub-mkimage -O i386-pc-eltorito -p /boot/grub -o "$IMAGE/boot/grub/i386-pc/eltorito.img" \
  biosdisk iso9660 part_msdos part_gpt normal search search_fs_file configfile linux

# UEFI: shim assinado pela Microsoft + GRUB de CD assinado pela Canonical,
# para dar boot mesmo com o Secure Boot ligado
SHIM="$CHROOT$(chroot "$CHROOT" readlink -f /usr/lib/shim/shimx64.efi.signed)"
GRUBCD="$CHROOT/usr/lib/grub/x86_64-efi-signed/gcdx64.efi.signed"
[ -f "$SHIM" ] && [ -f "$GRUBCD" ] || die "faltam shim-signed ou grub-efi-amd64-signed no sistema"
EFIDIR="$WORK/efi"; rm -rf "$EFIDIR"; mkdir -p "$EFIDIR/EFI/BOOT" "$EFIDIR/boot/grub"
cp "$SHIM" "$EFIDIR/EFI/BOOT/BOOTX64.EFI"
cp "$GRUBCD" "$EFIDIR/EFI/BOOT/grubx64.efi"
cp "$CHROOT/usr/lib/shim/mmx64.efi" "$EFIDIR/EFI/BOOT/mmx64.efi"
cat > "$EFIDIR/boot/grub/grub.cfg" <<'EOF'
search --set=root --file /.disk/menta-os
set prefix=($root)/boot/grub
configfile $prefix/grub.cfg
EOF
cp "$EFIDIR/boot/grub/grub.cfg" "$EFIDIR/EFI/BOOT/grub.cfg"
EFIIMG="$WORK/efi.img"; rm -f "$EFIIMG"
mkfs.vfat -C -n MENTA_EFI "$EFIIMG" 10240 >/dev/null
mcopy -s -i "$EFIIMG" "$EFIDIR/EFI" "$EFIDIR/boot" ::/
# A mesma pasta EFI dentro do disco, para placas-mãe que leem direto do ISO
rm -rf "$IMAGE/EFI"; cp -r "$EFIDIR/EFI" "$IMAGE/"

xorriso -as mkisofs -r -V "$LABEL" -J -joliet-long -l -iso-level 3 \
  --grub2-mbr /usr/lib/grub/i386-pc/boot_hybrid.img -partition_offset 16 --mbr-force-bootable \
  -append_partition 2 0xEF "$EFIIMG" -appended_part_as_gpt \
  -c boot.catalog -b boot/grub/i386-pc/eltorito.img -no-emul-boot -boot-load-size 4 \
  -boot-info-table --grub2-boot-info \
  -eltorito-alt-boot -e '--interval:appended_partition_2:all::' -no-emul-boot \
  -o "$ISO" "$IMAGE" 2>&1 | grep -v -E '^xorriso : (UPDATE|NOTE)' || true
[ -s "$ISO" ] || die "o xorriso não gerou a ISO"
( cd "$(dirname "$ISO")" && sha256sum "$(basename "$ISO")" > "$(basename "$ISO").sha256" )

log "Pronto!"
ls -lh "$ISO"
echo "Teste numa máquina virtual ou grave num pendrive (veja o README)."
