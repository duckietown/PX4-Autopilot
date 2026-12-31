# PX4 for the Duckiedrone DD24-B and DD24-C

This branch is PX4 [`v1.18.0`](https://github.com/PX4/PX4-Autopilot/tree/v1.18.0) plus the changes needed by the Duckiedrone. One firmware file runs on both variants:

| Variant | Flight Controller | Motion sensor (IMU) | ESC |
|---|---|---|---|
| DD24-B | Mamba F405 MK2 V2 | ICM-42688-P | 60 A |
| DD24-C | K320 F405 V2 | LSM6DSK320X | 65 A |

The virtual Duckiedrone in the Duckiematrix runs the same PX4 version. It has no Flight Controller, so PX4 runs as a normal program in a Docker image instead of a firmware file.

To install the firmware on a Duckiedrone, follow the [Duckiedrone operation manual](https://docs.duckietown.com/ente/opmanual-dd24/).

## Changed files

To see the exact changes, run `git diff 935addf1d6` on this branch (the PX4 `v1.18.0` commit).

### Duckiedrone setup

These files are in `boards/diatone/mamba-f405-mk2/`.

| File | Change | Reason |
|---|---|---|
| `dd24.px4board` (new) | Defines the `dd24` build. Removes the GPS, compass, barometer, SD card, radio receiver, and optical flow parts. Adds the LSM6DSK320X driver (`LSM6DSV`), the range finder height, and the buzzer. | The Duckiedrone does not use the removed parts, and the firmware has to fit in 1 MB of flash memory. |
| `init/rc.board_defaults` | Sets the default parameters of the Duckiedrone. Erases all saved parameters once when the parameter version changes. | No parameter file has to be loaded, and values saved by an older firmware cannot stay behind. |
| `init/rc.board_sensors` | Starts the ICM-42688-P. If it is not found, starts the LSM6DSK320X. Sets the motor order and the battery current scale (`BAT1_A_PER_V`) for the variant that was found. | The same file has to work on both variants. |

### Board hardware

These files are also in `boards/diatone/mamba-f405-mk2/`.

| File | Change | Reason |
|---|---|---|
| `src/board_config.h` | Defines the buzzer pin (PA8). Adds ADC channel 13. | The buzzer had no pin, and channel 13 is the battery current input. |
| `src/spi.cpp` | Adds the LSM6DSK320X on the SPI1 bus. | Without this entry, PX4 cannot start the sensor. |
| `src/init.c` | Compiles the SD card startup only when SD card support is on. | The build fails without SD card support otherwise. |
| `nuttx-config/nsh/defconfig` | Turns off SD card and FAT file system support. | Saves flash memory. |

### Shared files

| File | Change | Reason |
|---|---|---|
| `ROMFS/px4fmu_common/init.d/airframes/CMakeLists.txt` | The `dd24` build includes only the `4001_quad_x` airframe. | Saves flash memory. Other builds are not affected. |
| `cmake/kconfig.cmake` | The `dd24` build stores the actuator and event descriptions on the board. | QGroundControl needs them to show the **Actuators** page and readable messages. Other builds are not affected. |
| `src/lib/parameters/DynamicSparseLayer.h` | The destructor no longer frees the parameter memory. | Works around [PX4 issue #24823](https://github.com/PX4/PX4-Autopilot/issues/24823): default parameters set at startup can be lost. This is the only change to the PX4 core, and it applies to every build. |

### Virtual Duckiedrone

These files are in the root folder. They are only used for the Docker image.

| File | Change | Reason |
|---|---|---|
| `Dockerfile` (new) | Builds PX4 for a computer (`px4_sitl_default`). Selects the RotorPy simulator and the `10040` airframe, copies `init/rc.board_defaults` into the image, sets `MC_BAT_SCALE_EN` to 0, and turns off PX4's simulated GPS, compass and barometer. | RotorPy simulates the flight in the Duckiematrix. The simulated motors do not get weaker as the battery drains, so PX4 must not correct for it. The physical Duckiedrone has no GPS, compass or barometer. |
| `px4_entrypoint.sh`, `px4_healthcheck.sh` (new) | Apply the parameters of `init/rc.board_defaults`, except the airframe and the hardware ones. Start PX4, stop it when the simulator disconnects, and check that it has started. | The virtual Duckiedrone flies with the same PX4 settings as the physical one. Docker can restart PX4 by itself. |
| `dt-px4-gate-entrypoint.sh`, `dt-px4-gate-healthcheck.sh` (new) | Start PX4 only on a virtual Duckiedrone. | The same image is also installed on physical Duckiedrones, where it has to do nothing. |

From `boards/diatone/mamba-f405-mk2/`, only `init/rc.board_defaults` applies to the virtual Duckiedrone. A changed default parameter reaches it with the next Docker image. If the simulator needs a different value, set it in the `Dockerfile` as `PX4_PARAM_<name>`.

Only the `dd24` build and the virtual Duckiedrone image are used on this branch.

## Versions

A release is named `v<PX4 version>-<Duckietown version>`, for example `v1.18.0-1.0.0`. QGroundControl shows the two numbers as **Firmware Version** and **Custom Fw. Ver.**

| Duckietown version | Meaning |
|---|---|
| `1.0.1` | A fix. The saved parameters and calibrations are kept. |
| `1.1.0` | New default parameters. The saved parameters are erased, and the Duckiedrone has to be calibrated again. |
| `2.0.0` | A large change, such as new hardware. |

The number starts again at `1.0.0` for each new PX4 version.

When the default parameters change, increase `PARAM_DEFAULTS_VER` in `init/rc.board_defaults`. This is what erases the saved parameters on the next start.

## Build

Both builds need Docker and the source code:

```bash
git clone --branch 1.18.0-duckiedrone --recursive https://github.com/duckietown/PX4-Autopilot.git
cd PX4-Autopilot
```

### Firmware file for the physical Duckiedrone

1. Set the version number with a local tag:

   ```bash
   git tag v1.18.0-1.0.0
   ```

   Do not push this tag. Tags that start with `v` start the PX4 release workflows.

2. Build:

   ```bash
   docker run --rm --user "$(id -u):$(id -g)" -e HOME=/tmp -v "$PWD:$PWD" -w "$PWD" \
     px4io/px4-dev:v1.18.0 make diatone_mamba-f405-mk2_dd24
   ```

The firmware file is `build/diatone_mamba-f405-mk2_dd24/diatone_mamba-f405-mk2_dd24.px4`.

### Docker image for the virtual Duckiedrone

```bash
docker build -t duckietown/dt-px4:ente-amd64 .
```

`duckietown/dt-px4:ente-amd64` is the image name that the virtual Duckiedrone uses on a computer with an Intel or AMD processor.
