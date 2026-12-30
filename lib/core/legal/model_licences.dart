import 'package:flutter/foundation.dart';

/// Licence notices for the AI models the app downloads. Shown on the app's
/// open-source licences page next to the packages and fonts (Flutter adds
/// those automatically). Gemma's terms require the notice below with any
/// redistribution; the same text is in the model release's NOTICE.txt.
abstract final class ModelLicences {
  static const gemmaNotice =
      'Gemma is provided under and subject to the Gemma Terms of Use found '
      'at ai.google.dev/gemma/terms';

  static const _gemma =
      '$gemmaNotice\n\n'
      'Use of Gemma is subject to the Gemma Prohibited Use Policy: '
      'https://ai.google.dev/gemma/prohibited_use_policy\n\n'
      'Model file: Gemma3-1B-IT_multi-prefill-seq_q4_ekv4096.litertlm '
      '(litert-community/Gemma3-1B-IT), redistributed unmodified.';

  static const _whisper = '''
MIT License

Copyright (c) 2022 OpenAI

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.''';

  static const _voice =
      'Inflect-Nano v2 (sasha-denisov/inflect-nano-v2-litert) and Matcha-TTS '
      '(litert-community/Matcha-TTS), redistributed unmodified. Licensed by '
      'their authors under the licences stated on their model pages:\n'
      'https://huggingface.co/sasha-denisov/inflect-nano-v2-litert\n'
      'https://huggingface.co/litert-community/Matcha-TTS';

  /// (package names, licence text) pairs, as shown on the licences page.
  static const entries = <(List<String>, String)>[
    (['Gemma 3 1B (AI model, Google)'], _gemma),
    (['Whisper Base (AI model, OpenAI)'], _whisper),
    (['Inflect-Nano v2 and Matcha-TTS (AI voice models)'], _voice),
  ];

  /// Call once at start-up.
  static void register() {
    LicenseRegistry.addLicense(() async* {
      for (final (packages, text) in entries) {
        yield LicenseEntryWithLineBreaks(packages, text);
      }
    });
  }
}
