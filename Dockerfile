# syntax=docker/dockerfile:1.6

ARG SDK_VERSION=6.0.0-alpha.1

FROM ghcr.io/geode-sdk/sdk:android-$SDK_VERSION AS build-android32

WORKDIR /workspace
COPY . .

RUN --mount=type=cache,target=/cpm-cache,id=cpm-android32 \
    --mount=type=cache,target=/opt/sccache/cache,id=sccache-android32 \
    --mount=type=bind,from=bindings,target=/bindings \
    cmake --preset android32-cache --presets-file /docker/CMakePresets.json \
    && cmake --build --preset android32-cache --presets-file /docker/CMakePresets.json \
    && sccache --show-stats

FROM scratch AS export-android32
COPY --from=build-android32 /workspace/build-android32/*.geode .
COPY --from=build-android32 /workspace/build-android32/*.debug.so .


FROM ghcr.io/geode-sdk/sdk:android-$SDK_VERSION AS build-android64

WORKDIR /workspace
COPY . .

RUN --mount=type=cache,target=/cpm-cache,id=cpm-android64 \
    --mount=type=cache,target=/opt/sccache/cache,id=sccache-android64 \
    --mount=type=bind,from=bindings,target=/bindings \
    cmake --preset android64-cache --presets-file /docker/CMakePresets.json \
    && cmake --build --preset android64-cache --presets-file /docker/CMakePresets.json \
    && sccache --show-stats

FROM scratch AS export-android64
COPY --from=build-android64 /workspace/build-android64/*.geode .
COPY --from=build-android64 /workspace/build-android64/*.debug.so .


FROM ghcr.io/geode-sdk/sdk:ios-$SDK_VERSION AS build-ios

WORKDIR /workspace
COPY . .

RUN --mount=type=cache,target=/cpm-cache,id=cpm-ios \
    --mount=type=cache,target=/opt/sccache/cache,id=sccache-ios \
    --mount=type=bind,from=bindings,target=/bindings \
    cmake --preset ios-cache --presets-file /docker/CMakePresets.json \
    && cmake --build --preset ios-cache --presets-file /docker/CMakePresets.json \
    && sccache --show-stats

FROM scratch AS export-ios
COPY --from=build-ios /workspace/build-ios/*.geode .
COPY --from=build-ios /workspace/build-ios/*.debug.dylib .


FROM ghcr.io/geode-sdk/sdk:macos-$SDK_VERSION AS build-mac

WORKDIR /workspace
COPY . .

RUN --mount=type=cache,target=/cpm-cache,id=cpm-mac \
    --mount=type=cache,target=/opt/sccache/cache,id=sccache-mac \
    --mount=type=bind,from=bindings,target=/bindings \
    cmake --preset mac-cache --presets-file /docker/CMakePresets.json \
    && cmake --build --preset mac-cache --presets-file /docker/CMakePresets.json \
    && sccache --show-stats

FROM scratch AS export-mac
COPY --from=build-mac /workspace/build-mac/*.geode .
COPY --from=build-mac /workspace/build-mac/*.debug.dylib .


FROM ghcr.io/geode-sdk/sdk:windows-$SDK_VERSION AS build-win

WORKDIR /workspace
COPY . .

RUN --mount=type=cache,target=/cpm-cache,id=cpm-win \
    --mount=type=cache,target=/opt/sccache/cache,id=sccache-win \
    --mount=type=bind,from=bindings,target=/bindings \
    cmake --preset win-cache --presets-file /docker/CMakePresets.json \
    && cmake --build --preset win-cache --presets-file /docker/CMakePresets.json \
    && sccache --show-stats

FROM scratch AS export-win
COPY --from=build-win /workspace/build-win/*.geode .
COPY --from=build-win /workspace/build-win/*.pdb .
COPY --from=build-win /workspace/build-win/*.lib .


FROM ghcr.io/geode-sdk/sdk:windows-$SDK_VERSION AS build-merge

WORKDIR /workspace

COPY --from=export-win /*.geode ./win
COPY --from=export-android32 /*.geode ./android32
COPY --from=export-android64 /*.geode ./android64
COPY --from=export-mac /*.geode ./mac
COPY --from=export-ios /*.geode ./ios

RUN mapfile -d "" files < <(find . -type f -name "*.geode" -print0 | sort -z) \
    && test "${#files[@]}" -gt 0 \
    && mkdir -p output \
    && geode package merge "${files[@]}" \
    && cp "${files[0]}" output/

FROM scratch AS export-merge

COPY --from=build-merge /workspace/output/*.geode .
COPY --from=export-android32 /*.debug.so .
COPY --from=export-android64 /*.debug.so .
COPY --from=export-ios /*.debug.dylib .
COPY --from=export-mac /*.debug.dylib .
COPY --from=export-win /*.pdb .
COPY --from=export-win /*.lib .
