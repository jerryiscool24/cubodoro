import 'package:cubodoro/domain/models/check_in.dart';
import 'package:cubodoro/domain/models/check_in_answer.dart';
import 'package:cubodoro/domain/models/check_in_kind.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/check_in/view_models/check_in_view_model.dart';
import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/view_models/cube_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The check-in card: shows the [CheckInViewModel.pending] check-in of
/// [CubeViewModel.checkIn], if any, and answers it there. Nothing
/// otherwise.
///
/// A screen reader reads the question out as the card appears (a live
/// region), and its buttons are plain buttons it can press. The card fades
/// in, rising a little unless Reduce Motion is on.
class CheckInCard extends StatelessWidget {
  /// Creates the card.
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<CubeViewModel>().checkIn;
    return ListenableBuilder(
      listenable: viewModel,
      builder: (context, _) {
        final checkIn = viewModel.pending;
        if (checkIn == null) return const SizedBox.shrink();
        // A new key per check-in replays the entrance for each one.
        return Padding(
          padding: const EdgeInsets.all(AppTheme.sheetPadding),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppTheme.checkInMaxWidth,
            ),
            child: _Entrance(
              key: ObjectKey(checkIn),
              child: _Card(checkIn, viewModel: viewModel),
            ),
          ),
        );
      },
    );
  }
}

/// The card asking [checkIn]'s question, with its two answers.
class _Card extends StatelessWidget {
  const new(this.checkIn, {required this.viewModel});

  final CheckIn checkIn;
  final CheckInViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final (question, stay, moveOn) = switch (checkIn.kind) {
      CheckInKind.afterFocus => (
        strings.checkInDoneQuestion(checkIn.task.title),
        strings.checkInKeepGoing,
        strings.checkInDone,
      ),
      CheckInKind.afterBreak => (
        strings.checkInBackQuestion(checkIn.task.title),
        strings.checkInContinue,
        strings.checkInSwitchTask,
      ),
    };
    return Semantics(
      container: true,
      liveRegion: true,
      label: question,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.sheet,
          borderRadius: BorderRadius.circular(AppTheme.cardRadius),
          border: Border.all(color: AppTheme.hairline),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppTheme.sheetPadding),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ExcludeSemantics(
                child: Text(
                  question,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: AppTheme.sheetPadding),
              Row(
                children: [
                  Expanded(
                    child: SecondaryButton(
                      onPressed: () => viewModel.answer(CheckInAnswer.stay),
                      child: Text(stay),
                    ),
                  ),
                  const SizedBox(width: AppTheme.sheetPadding),
                  Expanded(
                    child: PrimaryButton(
                      onPressed: () => viewModel.answer(CheckInAnswer.moveOn),
                      child: Text(moveOn),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades [child] in, rising into place unless Reduce Motion is on.
class _Entrance extends StatelessWidget {
  const new({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppTheme.checkInEntrance,
      curve: Curves.easeOut,
      builder: (context, shown, child) => Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, still ? 0 : (1 - shown) * AppTheme.checkInRise),
          child: child,
        ),
      ),
      child: child,
    );
  }
}
