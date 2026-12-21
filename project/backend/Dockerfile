FROM dart:stable AS runtime
WORKDIR /app
COPY backend ./backend
RUN printf 'name: screw\ndescription: Standalone authoritative SCREW game service.\npublish_to: none\nenvironment:\n  sdk: ">=3.4.0 <4.0.0"\ndependencies:\n  crypto: ^3.0.6\n' > pubspec.yaml && dart pub get
COPY lib/config ./lib/config
COPY lib/engine ./lib/engine
ENV SCREW_BIND=0.0.0.0 \
    SCREW_DATA_FILE=/data/screw.json \
    SCREW_TURN_SECONDS=40
VOLUME ["/data"]
EXPOSE 10000
CMD ["dart", "run", "backend/bin/server.dart"]
