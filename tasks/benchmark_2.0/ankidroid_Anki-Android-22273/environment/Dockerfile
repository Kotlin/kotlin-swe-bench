FROM ghcr.io/goldpatch/kotlin-swe-bench/ankidroid_anki-android:persistent-pr-22273
RUN apt-get update -qq && apt-get install -y --no-install-recommends tmux python3 && pip install --quiet asciinema || true
COPY seal_git_history.sh /tmp/seal_git_history.sh
RUN bash /tmp/seal_git_history.sh /home/Anki-Android
WORKDIR /home/Anki-Android
