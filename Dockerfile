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

# RotorPy is the Duckiematrix physics engine, 10040 is the quadrotor airframe
ENV PX4_SIMULATOR=rotorpy \
    PX4_SYS_AUTOSTART=10040 \
    PX4_PARAM_MPC_THR_CURVE=2

COPY --from=builder /workspaces/PX4-Autopilot/build/px4_sitl_default/bin ./build/px4_sitl_default/bin
COPY --from=builder /workspaces/PX4-Autopilot/build/px4_sitl_default/etc ./build/px4_sitl_default/etc
COPY px4_entrypoint.sh px4_healthcheck.sh dt-px4-gate-entrypoint.sh dt-px4-gate-healthcheck.sh /usr/local/bin/

# Fail the build if a shared library is missing
RUN ! ldd ./build/px4_sitl_default/bin/px4 | grep "not found"

HEALTHCHECK --interval=20s --timeout=5s --start-period=60s --retries=1 \
    CMD /usr/local/bin/dt-px4-gate-healthcheck.sh

ENTRYPOINT ["/usr/local/bin/dt-px4-gate-entrypoint.sh"]
