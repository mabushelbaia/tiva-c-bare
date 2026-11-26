# tiva-c-bare

Bare-metal starter project for the **TM4C123GH6PM** on the **EK-TM4C123GXL Launchpad**,
built with `arm-none-eabi-gcc` and flashed with **lm4flash**. No vendor SDK required:
registers are accessed through vendored CMSIS device headers (struct style,
e.g. `GPIOF->DATA`).

## Layout

```
.
├── Makefile        build / flash / size / info / format / hooks / clean
├── linker.ld       TM4C123GH6PM memory map (256K flash, 32K SRAM)
├── device/         CMSIS register headers + startup/system
│   ├── startup_TM4C123.c   vector table + reset handler (weak named handlers)
│   ├── system_TM4C123.c    SystemInit / SystemCoreClock (clock + FPU setup)
│   └── cmsis_core/         ARM CMSIS core headers
└── src/
    └── main.c      application source (blink example)
```

## Prerequisites

You need `arm-none-eabi-gcc` (ideally with newlib), `lm4flash`, and `clang-format`.

**macOS**

```sh
brew install --cask gcc-arm-embedded         # Arm GNU Toolchain (with newlib); asks for sudo
brew install lm4tools clang-format
```

The cask installs to `/Applications/ArmGNUToolchain/<version>/` and is not added
to `PATH`; the Makefile finds the newest version there automatically. No USB
driver is needed for the Launchpad's ICDI debugger.

**Debian / Ubuntu**

```sh
sudo apt install gcc-arm-none-eabi binutils-arm-none-eabi libnewlib-arm-none-eabi lm4flash clang-format
```

**Arch Linux**

```sh
yay -S arm-none-eabi-gcc arm-none-eabi-newlib lm4flash clang
```

### Toolchain selection

`make info` prints the compiler and C library in use. To pick a specific
toolchain, pass its `bin/` directory (an empty value means "use `PATH`"):

```sh
make TOOLCHAIN_DIR=/path/to/arm-none-eabi/bin
make TOOLCHAIN_DIR=                         # whatever arm-none-eabi-gcc is on PATH
```

With newlib present the build links newlib-nano with stub syscalls
(`nano.specs` + `nosys.specs`), so `memcpy`, `snprintf`, `malloc` etc. work.
Without it (e.g. Homebrew's `arm-none-eabi-gcc` formula) the Makefile falls back
to a freestanding build (`-ffreestanding -nostdlib -lgcc`): fine for
register-level code, but any libc call fails to link.

## Build & flash

Connect the Launchpad's **DEBUG** USB port (power switch set to DEBUG), then:

```sh
make          # -> build/bin/firmware.{axf,bin,map}
make flash    # build + flash with lm4flash
make size     # section sizes
make info     # show toolchain + libc in use
make clean
```

## Formatting

```sh
make format        # clang-format src/ in place
make format-check  # fail if anything is unformatted
make hooks         # once per clone: enable the clang-format pre-commit hook
```
