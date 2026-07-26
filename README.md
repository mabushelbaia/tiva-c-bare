# tiva-c-bare

Bare-metal starter project for the **TM4C123GH6PM** on the **EK-TM4C123GXL Launchpad**,
built with `arm-none-eabi-gcc` and flashed with **lm4flash**. No vendor SDK required:
registers are accessed through vendored CMSIS device headers (struct style,
e.g. `GPIOF->DATA`).

## Layout

```
.
├── Makefile        build / flash / size / format / clean
├── linker.ld       TM4C123GH6PM memory map (256K flash, 32K SRAM)
├── device/         CMSIS register headers + startup/system
│   ├── startup_TM4C123.c   vector table + reset handler (weak named handlers)
│   ├── system_TM4C123.c    SystemInit / SystemCoreClock (clock + FPU setup)
│   └── cmsis_core/         ARM CMSIS core headers
└── src/
    └── main.c      application source (blink example)
```

## Prerequisites
```sh
sudo apt install gcc-arm-none-eabi binutils-arm-none-eabi lm4flash   # Debian/Ubuntu
```
```sh
   brew install arm-none-eabi-gcc lm4tools   # macOS
```
```sh
yay -S arm-none-eabi-gcc arm-none-eabi-newlib  lm4flash # Arch Linux
``

## Build & flash

```sh
make          # -> build/bin/firmware.{axf,bin}
make flash    # build + flash with lm4flash
make size     # binary size
make clean
```

## Formatting

```sh
make format        # clang-format src/ in place
make format-check  # fail if anything is unformatted
```
