# Menta OS 1.0 "Folha" — kit da ISO

Este kit gera uma ISO **de verdade** do Menta OS: um sistema Linux leve que você pode
testar ao vivo pelo pendrive e instalar no computador.

- **Base:** Ubuntu 24.04 LTS (a mesma base do Linux Mint 22), com suporte até 2029.
- **Área de trabalho:** Xfce, a mesma da edição leve do Linux Mint, configurada com visual de celular:
  - barra de status fina no topo: menu, relógio no centro, rede, som, notificações e bateria
  - dock de vidro arredondado embaixo (Plank, tema "Menta"), que some quando uma janela encosta
  - tema Orchis verde com cantos arredondados, ícones Papirus e fonte Inter
  - sem ícones na área de trabalho, só o papel de parede
  - tela de entrada e de bloqueio no estilo de celular (slick-greeter + light-locker), com relógio grande
  - tela de boot animada com o logo do Menta
- **Leve de verdade:** medido numa máquina virtual com 4 GB, a sessão ao vivo ocupa cerca de
  **640 MB de RAM** já com a área de trabalho e o terminal abertos. Roda bem com 2 GB.
  Só entram apps que não ficam rodando em segundo plano. Nada de
  serviços de calendário ou indexadores, e nada de snaps.
- **Já vem com:** navegador (Epiphany), Arquivos (Thunar), Terminal, Editor de texto (Mousepad),
  Calculadora, Gerenciador de tarefas, Captura de tela, Visualizador de imagens e de PDF,
  compactador, Discos, Synaptic (para instalar programas) e o **Menta Web**
  (a versão que roda no navegador, como app).
- **Programas do Windows (.exe):** o Wine 9 vem instalado, com suporte a 32 e 64 bits. É só dar
  dois cliques no `.exe` ou no `.msi`. Muitos programas funcionam, mas não todos: jogos com
  antitrapaça, Office e Adobe costumam falhar. Para apps que têm versão para Linux (Discord,
  Spotify, Chrome, Steam, VS Code), prefira o `.deb` oficial. O Wine não gasta memória enquanto
  não está em uso, mas ocupa cerca de 1,3 GB a mais no disco (a ISO passou de 1,4 para 1,7 GB).
- **Em português:** idioma pt-BR, teclado ABNT2 (br) e fuso de São Paulo.
- **Instalador:** Calamares, com particionamento automático ou manual.

## Baixar a ISO pronta

A ISO (1,7 GB) está na pasta [`iso/`](iso/), dividida em 20 partes de até 90 MB, porque o
GitHub não aceita arquivos maiores que 100 MB.

1. Na página do repositório, clique em **Code › Download ZIP** e extraia o arquivo
   (ou, no terminal: `git clone https://github.com/matheusvinicius0080-sys/menta-os`).
2. No terminal, entre na pasta `iso` e junte as partes:

```bash
cat menta-os-1.0-amd64.iso.part* > menta-os-1.0-amd64.iso
```

3. Confira se a ISO ficou inteira (tem que aparecer `menta-os-1.0-amd64.iso: OK` ou `SUCESSO`):

```bash
sha256sum -c menta-os-1.0-amd64.iso.sha256
```

4. Grave no pendrive com o **Criador de disco de inicialização** do Ubuntu ou o balenaEtcher.
   Se a tela gráfica não abrir num computador antigo, escolha no menu do pendrive
   **"Menta OS (modo de compatibilidade gráfica)"**.

## Como gerar a ISO

Você precisa de um computador (ou máquina virtual) com **Ubuntu 24.04 ou Linux Mint 22**,
64 bits, cerca de **25 GB livres** e internet. Leva de 20 a 40 minutos.

```bash
cd menta-os-iso
```

```bash
sudo ./build.sh
```

No fim aparece `menta-os-1.0-amd64.iso` (cerca de 1,7 GB) e o arquivo `.sha256` ao lado.

Se der erro no meio, rode `sudo ./build.sh` de novo: ele continua de onde parou.
Para recomeçar do zero:

```bash
sudo ./build.sh clean
```

Opções (variáveis de ambiente):

| Variável | Padrão | Para quê |
|---|---|---|
| `COMP` | `xz` | `zstd` gera mais rápido, mas a ISO fica uns 15% maior |
| `MIRROR` | `http://archive.ubuntu.com/ubuntu` | use um espelho mais perto, ex.: `http://br.archive.ubuntu.com/ubuntu` |
| `WORK` | `./work` | pasta de trabalho (precisa de ~15 GB) |
| `ISO` | `./menta-os-1.0-amd64.iso` | nome do arquivo final |

Exemplo:

```bash
sudo COMP=zstd MIRROR=http://br.archive.ubuntu.com/ubuntu ./build.sh
```

## Como testar

**Numa máquina virtual** (instala o QEMU se faltar):

```bash
./test-vm.sh
```

Para testar com UEFI:

```bash
./test-vm.sh menta-os-1.0-amd64.iso uefi
```

No VirtualBox: crie uma VM "Ubuntu (64-bit)" com 4 GB de RAM e 25 GB de disco, e
coloque a ISO no drive óptico.

**Num pendrive** (apaga tudo que estiver nele): use o balenaEtcher ou o
"Gravador de imagem USB" do Linux Mint. No terminal, troque `/dev/sdX` pelo seu pendrive
(confira com `lsblk`, porque o disco errado é apagado sem aviso):

```bash
sudo dd if=menta-os-1.0-amd64.iso of=/dev/sdX bs=4M status=progress oflag=sync
```

A sessão ao vivo entra direto, sem senha, com o usuário `menta`. Para instalar,
clique em **Instalar o Menta OS** no dock.

### O que já foi testado

Numa máquina virtual (QEMU, disco de 25 GB), do começo ao fim, em BIOS e em UEFI:

1. boot pela ISO, com o splash do Menta, até a área de trabalho ao vivo;
2. instalador em português, com fuso de São Paulo e teclado ABNT2 já escolhidos;
3. "Formatar o disco" cria uma partição ext4 e um arquivo de swap de 512 MB (em UEFI, também
   uma partição EFI de 300 MB e uma tabela GPT);
4. a instalação termina sem erros (cerca de 20 minutos numa VM sem aceleração);
5. o sistema instalado dá boot sozinho pelo disco, entra com o usuário criado e já vem
   com rede, `sudo` e `apt` funcionando, sem o instalador e sem os pacotes do modo ao vivo.

Em UEFI, o sistema instalado também dá boot quando a placa-mãe "esquece" a entrada de boot
(testado apagando a memória da firmware): a pasta reserva `EFI/BOOT` leva o shim, que recria a
entrada "Menta OS" sozinho.

Com o **Secure Boot ligado** (firmware com as chaves da Microsoft, como nos PCs comuns), também
foram testados: boot pela ISO, instalação completa e boot do sistema instalado.

O Wine foi testado na sessão ao vivo: rodou o 7-Zip para Windows em 32 e 64 bits e abriu um
programa com janela por clique duplo no gerenciador de arquivos. Depois, a ISO com o Wine foi
instalada do zero com Secure Boot ligado: no sistema instalado o Wine continua lá, o clique duplo
num `.exe` de 32 bits abriu o programa, e o sistema ocupou 4,9 GB de disco e ~600 MB de RAM.

Sem teste ainda: instalação ao lado do Windows e hardware de verdade.

## O que tem em cada pasta

| Caminho | Conteúdo |
|---|---|
| `build.sh` | o script que monta tudo, em 7 etapas |
| `packages.txt` | a lista de pacotes: adicione ou tire apps aqui |
| `overlay/` | arquivos copiados para dentro do sistema |
| `overlay/etc/xdg/xfce4/xfconf/` | tema, ícones, fonte, barra no topo, janelas e papel de parede padrão |
| `overlay/usr/share/plank/themes/Menta/` | o tema do dock |
| `overlay/etc/skel/.config/plank/dock1/launchers/` | os apps fixados no dock |
| `overlay/etc/lightdm/slick-greeter.conf` | a tela de entrada |
| `overlay/etc/calamares/` | o instalador, com a marca Menta |
| `overlay/usr/share/menta/web/` | o Menta Web (a versão no navegador) |
| `tools/` | geram os papéis de parede e o logotipo (só Python, sem bibliotecas extras) |
| `test-vm.sh` | abre a ISO no QEMU |

## Personalizar

- **Outro tema:** em `xsettings.xml` e `xfwm4.xml`, troque `Orchis-Green-Light` por
  `Orchis-Purple-Light`, `Orchis-Orange-Light` e similares, ou por `Orchis-Green-Dark` para o modo escuro.
- **Mais apps:** acrescente o nome do pacote em `packages.txt` e, se quiser no dock, crie um
  `.dockitem` em `overlay/etc/skel/.config/plank/dock1/launchers/`.
- **Outro papel de parede padrão:** os gerados ficam em `/usr/share/backgrounds/menta/`
  (`aurora`, `oceano`, `amanhecer`, `floresta`, `grafite`).

## Limites conhecidos

- **Secure Boot:** funciona sem desligar nada, porque a ISO e o sistema instalado usam o shim
  assinado pela Microsoft e o GRUB e o kernel assinados pela Canonical (os mesmos do Ubuntu).
  Drivers de fora do Ubuntu que não sejam assinados, como alguns da NVIDIA instalados à mão,
  vão pedir para cadastrar uma chave (MOK) no próximo boot.
- **Nome do sistema:** a ISO mostra "Menta OS", mas por dentro continua se identificando
  como Ubuntu (`ID=ubuntu`). Isso mantém o `apt`, os PPAs e os drivers funcionando.
- **Só 64 bits (amd64):** não há versão para ARM (Raspberry Pi, Macs com chip M).
