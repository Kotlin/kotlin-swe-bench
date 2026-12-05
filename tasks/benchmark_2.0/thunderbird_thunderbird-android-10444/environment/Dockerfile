# Self-contained build for thunderbird_thunderbird-android-10444.
# The base is built once by scripts/build_bases.sh (bases/thunderbird_thunderbird-android/Dockerfile.base-JDK-21).
FROM kotlin-bench/thunderbird_thunderbird-android:base-JDK-21

ARG MAX_WORKERS=2

COPY debug/check_git_changes.sh /home/
COPY debug/harbor-gradle.init.gradle /home/
COPY debug/prepare.sh /home/
COPY debug/seal_git_history.sh /home/

# Checks out the task's base commit, seals Git history so the upstream fix
# cannot be recovered, and warms the Gradle caches for offline agent runs.
RUN MAX_WORKERS=${MAX_WORKERS} bash /home/prepare.sh
RUN chmod +x /home/*.sh

RUN apt-get update -qq && \
  apt-get install -y --no-install-recommends tmux python3 && \
  apt-get clean && \
  rm -rf /var/lib/apt/lists/*

WORKDIR /home/thunderbird-android

# Android unit tests fetch Robolectric's android-all jars from Maven Central at
# test execution time, into ~/.m2, which the compile warm-up in prepare.sh never
# did. Warm with the verifier's own aggregate while the build still has network
# (same approach as thunderbird_thunderbird-android-9710); test failures are
# tolerated. The offline check then proves the caches suffice to compile every
# debug unit test and that the Robolectric jars are in the Maven cache.
# ROBOLECTRIC_REPO_URL defaults to Maven Central; pass a mirror as a build arg if
# Maven Central rate-limits the build (HTTP 429). See debug/robolectric-repo.init.gradle.
ARG ROBOLECTRIC_REPO_URL=https://repo1.maven.org/maven2
COPY debug/robolectric-repo.init.gradle /home/
RUN ROBOLECTRIC_REPO_URL=${ROBOLECTRIC_REPO_URL} ./gradlew --no-daemon --console=plain --continue --max-workers=${MAX_WORKERS} \
    -I /home/harbor-gradle.init.gradle -I /home/robolectric-repo.init.gradle harborDebugUnitTests || true
RUN ./gradlew --no-daemon --console=plain --continue --offline --rerun-tasks --max-workers=${MAX_WORKERS} \
    -I /home/harbor-gradle.init.gradle harborCompileDebugUnitTests \
    && find /root/.m2 -type f -path '*org/robolectric/android-all*' -name '*.jar' -print -quit | grep -q . \
    && find . -type d \( -path '*/build/reports' -o -path '*/build/test-results' \) -prune -exec rm -rf -- {} + \
    && rm -rf "$GRADLE_USER_HOME"/daemon "$GRADLE_USER_HOME"/native
