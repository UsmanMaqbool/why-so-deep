# Why-So-Deep / MAQBOOL (RA-L 2022): MATLAB code run with GNU Octave 11 + datatypes + statistics.
#
# What runs: the probabilistic decision layer (PDL) of MAQBOOL, i.e. the authors' m_model.m
# (bagged regression trees DT-50 / DT-100 on the authors' TokyoTM-val ground-truth file) and
# the re-ranking of eq. (12) of the paper on that data; plus a check of the bundled results/*.dat
# against Table I. The Tokyo 24/7 / Pitts250k test itself needs NetVLAD features or images that
# are not freely downloadable (see docker/REPLICATION_LOG.md).
#
# Build:  docker build -t osrr/usmanmaqbool__why-so-deep:demo .
# Run:    docker run --rm osrr/usmanmaqbool__why-so-deep:demo
#         (prints the Table I check, the NetVLAD vs MAQBOOL recalls and "[demo] RESULT: PASS|FAIL")
# Options (env): WSD_DIMS="512 4096"  WSD_NETS="tokyoTM"  WSD_SEED=42  WSD_OUT=<dir for models>
FROM gnuoctave/octave:11.1.0

ARG DATATYPES_VER=1.6.3
ARG STATISTICS_VER=2.1.4
RUN cd /tmp && \
    curl -fsSL --retry 5 -o datatypes.tar.gz https://github.com/pr0m1th3as/datatypes/releases/download/release-${DATATYPES_VER}/datatypes-${DATATYPES_VER}.tar.gz && \
    curl -fsSL --retry 5 -o statistics.tar.gz https://github.com/gnu-octave/statistics/releases/download/release-${STATISTICS_VER}/statistics-${STATISTICS_VER}.tar.gz && \
    octave-cli --eval "pkg install -global /tmp/datatypes.tar.gz; pkg install -global /tmp/statistics.tar.gz; pkg list" && \
    rm -f /tmp/*.tar.gz

# OpenMP OpenBLAS: limit threads to the --cpus quota.
ENV OMP_NUM_THREADS=3 OPENBLAS_NUM_THREADS=3

# Authors' PDL ground truth (post_computed_files/*_data.mat, ~33 MB) from the project page.
COPY docker/fetch_maqbool_data.sh /usr/local/bin/fetch_maqbool_data.sh
RUN bash /usr/local/bin/fetch_maqbool_data.sh /opt/maqbool-data

COPY . /opt/why-so-deep
RUN useradd -m -u 1000 wsd 2>/dev/null || useradd -m wsd
USER wsd
WORKDIR /opt/why-so-deep
ENV WSD_DATA=/opt/maqbool-data
CMD ["octave-cli", "--no-gui", "/opt/why-so-deep/docker/demo/run_demo.m"]
