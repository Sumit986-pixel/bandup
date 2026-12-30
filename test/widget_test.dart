import 'package:band_up/core/ai/model_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('model files are fetched from MODEL_URL/<file name>', () {
    const base =
        'https://github.com/someone/bandup-models/releases/download/models-v1';
    final f = ModelCatalog.speech.files.first;

    expect(f.urlIn(base).toString(), '$base/whisper_base_30s_i8.tflite');
    // A trailing slash in MODEL_URL does not double up.
    expect(f.urlIn('$base/'), f.urlIn(base));
  });
}
