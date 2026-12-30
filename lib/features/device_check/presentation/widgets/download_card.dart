import 'package:flutter/material.dart';

import '../../../../core/ai/model_catalog.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_fonts.dart';
import '../../../../core/utils/size_format.dart';

/// "One-time download 697 MB" card with one line per model.
class DownloadCard extends StatelessWidget {
  const DownloadCard({super.key, this.models = ModelCatalog.all});

  final List<ModelSpec> models;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final total = models.fold(0, (sum, m) => sum + m.sizeMb);
    final row = text.bodyMedium?.copyWith(fontSize: 13);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    'One-time download',
                    style: text.bodyMedium?.copyWith(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  formatMb(total),
                  style: const TextStyle(
                    fontFamily: AppFonts.heading,
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            for (final (i, m) in models.indexed) ...[
              if (i > 0) const SizedBox(height: 8),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    m.label,
                    style: row?.copyWith(color: AppColors.textSecondary),
                  ),
                  Text(
                    formatMb(m.sizeMb),
                    style: row?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
