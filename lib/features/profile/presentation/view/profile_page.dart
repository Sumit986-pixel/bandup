import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/router/app_routes.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/screen_back_button.dart';
import '../../../../exams/exam_module.dart';
import '../../domain/first_languages.dart';
import '../../domain/profile_repository.dart';
import '../bloc/profile_bloc.dart';
import '../widgets/band_selector.dart';
import '../widgets/picker_field.dart';

/// Screen 3: Set up your profile. Layout: docs/mockups/03_profile.png.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          ProfileBloc(repository: getIt<ProfileRepository>())
            ..add(const ProfileStarted()),
      child: const ProfileView(),
    );
  }
}

class ProfileView extends StatefulWidget {
  const ProfileView({super.key});

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  final _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final bloc = context.read<ProfileBloc>();
    final exam = getIt<ExamModule>();

    return BlocListener<ProfileBloc, ProfileState>(
      listener: (context, state) {
        switch (state.status) {
          case ProfileStatus.editing
              when _nameController.text.isEmpty && state.name.isNotEmpty:
            // Existing profile loaded: fill the name field once.
            _nameController.text = state.name;
          case ProfileStatus.saved:
            context.go(AppRoutes.home);
          case ProfileStatus.error:
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.errorMessage ?? 'Could not save')),
            );
          default:
            break;
        }
      },
      child: Scaffold(
        body: SafeArea(
          child: BlocBuilder<ProfileBloc, ProfileState>(
            builder: (context, state) {
              if (state.status == ProfileStatus.loading) {
                return const Center(child: CircularProgressIndicator());
              }
              return Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ScreenBackButton(
                              onPressed: () => context.canPop()
                                  ? context.pop()
                                  : context.go(AppRoutes.ieltsBasics),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Set up your profile',
                            style: text.headlineMedium?.copyWith(fontSize: 28),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'No account needed. This helps us tailor topics and feedback.',
                            style: text.bodyMedium?.copyWith(
                              fontSize: 14,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 22),
                          const _Label('Your name'),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _nameController,
                            onChanged: (v) => bloc.add(ProfileNameChanged(v)),
                            textCapitalization: TextCapitalization.words,
                            textInputAction: TextInputAction.done,
                            autofillHints: const [AutofillHints.givenName],
                            style: text.bodyMedium?.copyWith(fontSize: 15),
                            decoration: const InputDecoration(
                              hintText: 'Your first name',
                            ),
                          ),
                          const SizedBox(height: 18),
                          const _Label('Target band'),
                          const SizedBox(height: 8),
                          BandSelector(
                            bands: exam.targetBands,
                            selected: state.targetBand,
                            onSelected: (b) =>
                                bloc.add(ProfileTargetBandSelected(b)),
                          ),
                          const SizedBox(height: 18),
                          const _Label('Test date', optional: true),
                          const SizedBox(height: 6),
                          PickerField(
                            semanticLabel: 'Test date',
                            value: state.testDate == null
                                ? null
                                : formatShortDate(state.testDate!),
                            hint: 'Pick a date',
                            icon: Icons.calendar_today_outlined,
                            onTap: () => _pickDate(context, state.testDate),
                          ),
                          const SizedBox(height: 18),
                          const _Label('First language'),
                          const SizedBox(height: 6),
                          PickerField(
                            semanticLabel: 'First language',
                            value: state.firstLanguage.isEmpty
                                ? null
                                : state.firstLanguage,
                            hint: 'Choose your first language',
                            icon: Icons.keyboard_arrow_down_rounded,
                            onTap: () =>
                                _pickLanguage(context, state.firstLanguage),
                          ),
                          const SizedBox(height: 20),
                          const _PrivacyNote(),
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 8, 24, 28),
                    child: FilledButton(
                      onPressed:
                          state.isValid && state.status != ProfileStatus.saving
                          ? () => bloc.add(const ProfileSubmitted())
                          : null,
                      child: state.status == ProfileStatus.saving
                          ? const SizedBox.square(
                              dimension: 22,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: Colors.white,
                              ),
                            )
                          : const Text('Continue'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Future<void> _pickDate(BuildContext context, DateTime? current) async {
    // Close the keyboard so it doesn't pop back up when the picker closes.
    FocusScope.of(context).unfocus();
    final bloc = context.read<ProfileBloc>();
    final today = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: current ?? today.add(const Duration(days: 60)),
      firstDate: DateTime(today.year, today.month, today.day),
      lastDate: today.add(const Duration(days: 730)),
      helpText: 'IELTS test date',
    );
    if (picked != null) bloc.add(ProfileTestDateChanged(picked));
  }

  Future<void> _pickLanguage(BuildContext context, String current) async {
    FocusScope.of(context).unfocus();
    final bloc = context.read<ProfileBloc>();
    final picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          children: [
            for (final language in firstLanguages)
              ListTile(
                title: Text(language),
                trailing: language == current
                    ? const Icon(Icons.check, color: AppColors.primary)
                    : null,
                onTap: () => Navigator.of(context).pop(language),
              ),
          ],
        ),
      ),
    );
    if (picked != null) bloc.add(ProfileFirstLanguageChanged(picked));
  }
}

/// Field label: 13px/600, optional suffix in grey 500.
class _Label extends StatelessWidget {
  const _Label(this.text, {this.optional = false});

  final String text;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(fontSize: 13, fontWeight: FontWeight.w600);
    return Text.rich(
      TextSpan(
        text: text,
        style: style,
        children: [
          if (optional)
            const TextSpan(
              text: ' (optional)',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }
}

/// Green "Saved only on this phone" box.
class _PrivacyNote extends StatelessWidget {
  const _PrivacyNote();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.successSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(
              Icons.lock_outline_rounded,
              size: 18,
              color: AppColors.success,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Saved only on this phone. You can add Google backup later.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                fontSize: 13,
                height: 1.45,
                color: AppColors.successInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
