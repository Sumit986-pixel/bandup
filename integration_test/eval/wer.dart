import 'package:band_up/features/results/domain/fillers.dart';

/// Word error rate between a reference text and Whisper's transcript.
///
/// Both sides are normalised the same way: lower case, punctuation and
/// hyphens removed, digits 0–99 written as words, and filler sounds ("um",
/// "uh") dropped. Fillers are measured separately, so WER here is about the
/// words that carry meaning (what band scoring reads).
class WerResult {
  const WerResult({
    required this.referenceWords,
    required this.substitutions,
    required this.deletions,
    required this.insertions,
    required this.examples,
  });

  final int referenceWords;
  final int substitutions;
  final int deletions;
  final int insertions;

  /// Up to a few "said → heard" pairs, for the report.
  final List<String> examples;

  int get errors => substitutions + deletions + insertions;
  double get wer => referenceWords == 0 ? 0 : errors / referenceWords;

  /// Share of reference words Whisper got exactly right.
  double get wordAccuracy => referenceWords == 0
      ? 1
      : (referenceWords - substitutions - deletions) / referenceWords;
}

abstract final class Wer {
  static final _silence = RegExp(r'\[\[[^\]]*\]\]');

  /// The script text without macOS `say` commands like `[[slnc 2000]]`.
  static String spokenText(String script) =>
      script.replaceAll(_silence, ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static List<String> normalise(String text) {
    final cleaned = text
        .toLowerCase()
        .replaceAll(RegExp(r'[‘’]'), "'")
        .replaceAll(RegExp(r'[-–—/]'), ' ')
        .replaceAll(RegExp(r"[^a-z0-9' ]"), ' ');
    return [
      for (final w in cleaned.split(RegExp(r'\s+')))
        if (w.isNotEmpty && w != "'" && !Fillers.isPureFiller(w))
          ..._numberWords(w.replaceAll(RegExp(r"^'+|'+$"), '')),
    ].where((w) => w.isNotEmpty).toList();
  }

  static WerResult compute(String reference, String hypothesis) {
    final r = normalise(reference);
    final h = normalise(hypothesis);
    // Levenshtein over words, keeping the path for S/D/I counts.
    final d = List.generate(r.length + 1, (_) => List.filled(h.length + 1, 0));
    for (var i = 0; i <= r.length; i++) {
      d[i][0] = i;
    }
    for (var j = 0; j <= h.length; j++) {
      d[0][j] = j;
    }
    for (var i = 1; i <= r.length; i++) {
      for (var j = 1; j <= h.length; j++) {
        final sub = d[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1);
        final del = d[i - 1][j] + 1;
        final ins = d[i][j - 1] + 1;
        d[i][j] = sub < del ? (sub < ins ? sub : ins) : (del < ins ? del : ins);
      }
    }
    var i = r.length, j = h.length, s = 0, del = 0, ins = 0;
    final examples = <String>[];
    while (i > 0 || j > 0) {
      if (i > 0 &&
          j > 0 &&
          d[i][j] == d[i - 1][j - 1] + (r[i - 1] == h[j - 1] ? 0 : 1)) {
        if (r[i - 1] != h[j - 1]) {
          s++;
          examples.add('${r[i - 1]}→${h[j - 1]}');
        }
        i--;
        j--;
      } else if (i > 0 && d[i][j] == d[i - 1][j] + 1) {
        del++;
        examples.add('${r[i - 1]}→∅');
        i--;
      } else {
        ins++;
        examples.add('∅→${h[j - 1]}');
        j--;
      }
    }
    return WerResult(
      referenceWords: r.length,
      substitutions: s,
      deletions: del,
      insertions: ins,
      examples: examples.reversed.take(12).toList(),
    );
  }

  static const _ones = [
    'zero', 'one', 'two', 'three', 'four', 'five', 'six', 'seven', 'eight', //
    'nine', 'ten', 'eleven', 'twelve', 'thirteen', 'fourteen', 'fifteen', //
    'sixteen', 'seventeen', 'eighteen', 'nineteen',
  ];
  static const _tens = [
    '', '', 'twenty', 'thirty', 'forty', 'fifty', 'sixty', 'seventy', //
    'eighty', 'ninety',
  ];

  /// "78" → ["seventy", "eight"]; other words unchanged.
  static List<String> _numberWords(String w) {
    final n = int.tryParse(w);
    if (n == null || n < 0 || n > 99) return [w];
    if (n < 20) return [_ones[n]];
    return [_tens[n ~/ 10], if (n % 10 != 0) _ones[n % 10]];
  }
}
