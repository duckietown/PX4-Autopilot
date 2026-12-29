FROM px4io/px4-dev:v1.18.0 AS builder

WORKDIR /workspaces/PX4-Autopilot
COPY . .

# PX4 reads its version from this tag, and the Duckietown repo does not have it
RUN git config --global --add safe.directory '*' && \
    git tag -f v1.18.0 && \
    git submodule update --init --recursive --depth 1 --jobs 8 && \
    make px4_sitl_default

FROM ubuntu:24.04

RUN apt-get update && \
    apt-get install -y --no-install-recommends bc ca-certificates procps && \
    rm -rf /var/lib/apt/lists/*

WORKDIR /workspaces/PX4-Autopilot

# RotorPy is the Duckiematrix physics engine, 10040 is the quadrotor airframe.
# The other parameters come from the physical Duckiedrone's rc.board_defaults, see px4_entrypoint.sh.
# A PX4_PARAM_ value set here wins over that file:
# - MC_BAT_SCALE_EN 0: the simulated battery drains but the simulated motors do not get weaker,
#   so PX4 would add thrust that is not needed.
# - SENS_EN_*SIM 0: the airframe turns on PX4's simulated GPS, compass and barometer, and the
#   physical Duckiedrone has none of them.
ENV PX4_SIMULATOR=rotorpy \
    PX4_SYS_AUTOSTART=10040 \
    PX4_PARAM_MC_BAT_SCALE_EN=0 \
    PX4_PARAM_SENS_EN_GPSSIM=0 \
    PX4_PARAM_SENS_EN_MAGSIM=0 \
    PX4_PARAM_SENS_EN_BAROSIM=0

COPY --from=builder /workspaces/PX4-Autopilot/build/px4_sitl_default/bin ./build/px4_sitl_default/bin
COPY --from=builder /workspaces/PX4-Autopilot/build/px4_sitl_default/etc ./build/px4_sitl_default/etc
COPY boards/diatone/mamba-f405-mk2/init/rc.board_defaults ./
COPY px4_entrypoint.sh px4_healthcheck.sh dt-px4-gate-entrypoint.sh dt-px4-gate-healthcheck.sh /usr/local/bin/

# Fail the build if a shared library is missing
RUN ! ldd ./build/px4_sitl_default/bin/px4 | grep "not found"

HEALTHCHECK --interval=20s --timeout=5s --start-period=60s --retries=1 \
    CMD /usr/local/bin/dt-px4-gate-healthcheck.sh

ENTRYPOINT ["/usr/local/bin/dt-px4-gate-entrypoint.sh"]
