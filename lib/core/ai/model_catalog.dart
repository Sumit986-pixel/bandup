import 'package:equatable/equatable.dart';

enum ModelKind { speech, feedback, voice }

/// One file of a model. The app downloads it from `MODEL_URL/<file name>`
/// (the GitHub release); [repo] and [revision] record the Hugging Face commit
/// the hosted copy was taken from, so its bytes (and SHA-256) never change.
class ModelFile extends Equatable {
  const ModelFile({
    required this.repo,
    required this.revision,
    required this.path,
    required this.sizeBytes,
    required this.sha256,
  });

  /// Source Hugging Face repo, e.g. `litert-community/whisper-base`.
  final String repo;

  /// Source commit the hosted copy was taken from.
  final String revision;

  /// Path inside the source repo; its last part is the file name on disk
  /// and in the GitHub release.
  final String path;

  final int sizeBytes;

  /// Lower-case hex SHA-256 of the file's bytes.
  final String sha256;

  String get fileName => path.split('/').last;

  /// Download address: `<baseUrl>/<file name>` (baseUrl = `MODEL_URL`).
  Uri urlIn(String baseUrl) => Uri.parse('${_trimSlash(baseUrl)}/$fileName');

  static String _trimSlash(String s) =>
      s.endsWith('/') ? s.substring(0, s.length - 1) : s;

  @override
  List<Object?> get props => [repo, revision, path, sizeBytes, sha256];
}

/// One on-device model: what the user sees as a row on the download screen.
class ModelSpec extends Equatable {
  const ModelSpec({
    required this.kind,
    required this.label,
    required this.files,
  });

  final ModelKind kind;

  /// User-facing name, e.g. "Feedback AI".
  final String label;

  final List<ModelFile> files;

  int get sizeBytes => files.fold(0, (sum, f) => sum + f.sizeBytes);

  /// Download size in MB (decimal, like the mockup).
  int get sizeMb => (sizeBytes / 1000000).round();

  @override
  List<Object?> get props => [kind, label, files];
}

/// Single source of truth for model files, shared by Device Check, Model
/// Download and the AI services. Speech files come from the
/// flutter_edge_ai_speech 0.7.3 catalog (same commits and hashes).
abstract final class ModelCatalog {
  /// Whisper Base, int8 (+ its tokenizer). Tiny is the planned fallback.
  static const speech = ModelSpec(
    kind: ModelKind.speech,
    label: 'Speech recognition',
    files: [
      ModelFile(
        repo: 'litert-community/whisper-base',
        revision: 'ba2c613646edc2b72f5a51fa0b5b0b322e436101',
        path: 'whisper_base_30s_i8.tflite',
        sizeBytes: 77012960,
        sha256:
            'f6943d9d293138850b729e074057956c664891c57837692b1bac4608c4506cd1',
      ),
      ModelFile(
        repo: 'openai/whisper-base',
        revision: 'e37978b90ca9030d5170a5c07aadb050351a65bb',
        path: 'tokenizer.json',
        sizeBytes: 2480466,
        sha256:
            '27fc476bfe7f17299480be2273fc0608e4d5a99aba2ab5dec5374b4482d1a566',
      ),
    ],
  );

  /// Gemma 3 1B instruct, LiteRT-LM.
  static const feedback = ModelSpec(
    kind: ModelKind.feedback,
    label: 'Feedback AI',
    files: [
      ModelFile(
        repo: 'litert-community/Gemma3-1B-IT',
        // Pinned 2026-12-13. SHA-256 (same as CLAUDE.md) confirmed by a real
        // download on 2026-12-13: the hash check on the 584 MB file passed.
        revision: 'a9bd85643f05cdb1e5cd5af7ba4e74b0e8210ca0',
        path: 'Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm',
        sizeBytes: 584417280,
        sha256:
            '1325ae366d31950f137c9c357b9fa89448b176d76998180c08ceaca78bba98be',
      ),
    ],
  );

  /// Inflect-Nano v2 TTS bundle (6 files, installed together).
  static const voice = ModelSpec(
    kind: ModelKind.voice,
    label: 'Examiner voice',
    files: [
      ModelFile(
        repo: 'sasha-denisov/inflect-nano-v2-litert',
        revision: '4f03cf68b5447ab22cdfa8bd052a78c6c9763891',
        path: 'inflect_text_encoder_fp16.tflite',
        sizeBytes: 1782268,
        sha256:
            'c778f516b8557c69734f4d4308084c411b8d3a4575566385d163209bf504f083',
      ),
      ModelFile(
        repo: 'sasha-denisov/inflect-nano-v2-litert',
        revision: '4f03cf68b5447ab22cdfa8bd052a78c6c9763891',
        path: 'inflect_decoder_fp16.tflite',
        sizeBytes: 6375948,
        sha256:
            '155d5072f104248983015e82d1b90968ab2e87bd7f96c4016928fc83231efbd0',
      ),
      ModelFile(
        repo: 'litert-community/Matcha-TTS',
        revision: 'ee32148115e2dd25913f70b1d71b587c73e0866e',
        path: 'config.json',
        sizeBytes: 2071,
        sha256:
            '7363e9e4dda1613aebff7005f2e8c0c76d9b0a1cac31de0f3483bef3089c6906',
      ),
      ModelFile(
        repo: 'litert-community/Matcha-TTS',
        revision: 'ee32148115e2dd25913f70b1d71b587c73e0866e',
        path: 'g2p_dict.txt.gz',
        sizeBytes: 1762038,
        sha256:
            '5b3493a8cd4d20b72c7b91415afaf3f32335ebd81f349698e1cedc898c59f979',
      ),
      ModelFile(
        repo: 'litert-community/Matcha-TTS',
        revision: 'ee32148115e2dd25913f70b1d71b587c73e0866e',
        path: 'dp_g2p_matcha_fp16.tflite',
        sizeBytes: 25785872,
        sha256:
            '6e4b481f6874dfabc32ce73bf6f0ea1ba6ab5986ee6f76a27779364be8a53c73',
      ),
      ModelFile(
        repo: 'litert-community/Matcha-TTS',
        revision: 'ee32148115e2dd25913f70b1d71b587c73e0866e',
        path: 'g2p_meta.json',
        sizeBytes: 1904,
        sha256:
            '7b87bfeaaa072be236e8491d771b0cb97cc92c3e5d83e3558fff8849868810f5',
      ),
    ],
  );

  /// Download order: small speech model first, so a row turns "Ready" early.
  static const all = [speech, feedback, voice];

  static int get totalSizeBytes => all.fold(0, (sum, m) => sum + m.sizeBytes);

  /// Total one-time download in MB (decimal).
  static int get totalSizeMb => (totalSizeBytes / 1000000).round();
}
