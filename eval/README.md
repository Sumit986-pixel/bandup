# Accuracy evaluation (automated)

Runs 5 scripted mock tests (Part 1 + 2 + 3) through the app's real on-device
pipeline: Whisper → SpeechAnalyzer → IELTS scoring → Gemma. No one has to
speak: macOS `say` voices read the answers.

- `tests/tN.txt` — one test per file. Header: `#voice`, `#rate`, `#level`
  (the level the answers were written at; the author's judgement, not an
  examiner's), `#cue` (cue card topic). Then `id|part|question|answer`.
  `[[slnc 2000]]` in an answer inserts 2 s of silence (a known long pause).
- `integration_test/accuracy_eval_test.dart` — the on-device evaluation.
- `test/eval/calibration_test.dart` — fast check (no phone) that Vocabulary
  and Grammar bands stay within half a band of each script's level.

## Run

Needs: the phone connected, models already downloaded in the app.

```sh
# 1. Speak the scripts into 16 kHz WAVs (about 1 minute)
OUT=/tmp/bandup_eval; for t in eval/tests/t*.txt; do id=$(basename "$t" .txt); v=$(sed -n 's/^#voice=//p' "$t"); r=$(sed -n 's/^#rate=//p' "$t"); mkdir -p "$OUT/$id"; cp "$t" "$OUT/$id.txt"; grep -v '^#' "$t" | while IFS='|' read -r aid part q text; do [ -z "$aid" ] && continue; printf '%s' "$text" > "$OUT/$id/$aid.txt"; say -v "$v" -r "$r" --file-format=WAVE --data-format=LEI16@16000 -o "$OUT/$id/$aid.wav" -f "$OUT/$id/$aid.txt"; done; done

# 2. Copy them into the app's private files on the phone
adb push /tmp/bandup_eval /data/local/tmp/ && adb shell "chmod -R a+rX /data/local/tmp/bandup_eval && run-as com.example.band_up sh -c 'rm -rf files/eval && cp -r /data/local/tmp/bandup_eval files/eval'"

# 3. Run (about 20–25 min). --no-uninstall keeps the app and its 700 MB of models.
fvm flutter test integration_test/accuracy_eval_test.dart -d <device-id> --no-uninstall | grep EVAL

# Full JSON report afterwards
adb exec-out run-as com.example.band_up cat files/eval/report.json > /tmp/bandup_eval_report.json

# Check the scoring calibration on Whisper's real transcripts (no phone)
BANDUP_EVAL_REPORT=/tmp/bandup_eval_report.json fvm flutter test test/eval
```

## Limits

- Synthetic voices are clearer than real students, so Whisper accuracy here
  is a best case. They also speak at ~140–150 words/min whatever `#rate`
  says, so Fluency (pace) is not meaningfully tested.
- Band accuracy can only be proven against examiner-graded recordings; this
  checks consistency and ranking.
