import 'dart:ui';

import 'package:cubodoro/domain/models/quote.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/app_buttons.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/cube/widgets/cube_view.dart';
import 'package:cubodoro/ui/quote/view_models/quote_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The daily quote: one quote and its author on a frosted-glass card over
/// the blurred cube, on the first launch of each day.
///
/// Continue, or a tap anywhere, calls [onDone]; a long-press on the card
/// shares the quote. The card fades in, rising a little unless Reduce
/// Motion is on. A screen reader reads the quote and its author as one
/// label, with sharing as the card's long-press action. If there is no
/// quote today, the screen calls [onDone] at once.
class QuoteView extends StatelessWidget {
  /// Creates the daily quote screen, which calls [onDone] when the user
  /// dismisses it.
  const new({required this.onDone, super.key});

  /// Called when the user taps Continue or anywhere on the screen.
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<QuoteViewModel>(
      create: (context) => context.read<CreateQuote>()(),
      child: _QuoteScreen(onDone: onDone),
    );
  }
}

class _QuoteScreen extends StatefulWidget {
  const new({required this.onDone});

  final VoidCallback onDone;

  @override
  State<_QuoteScreen> createState() => _QuoteScreenState();
}

class _QuoteScreenState extends State<_QuoteScreen> {
  late final QuoteViewModel _viewModel = context.read<QuoteViewModel>();
  bool _done = false;

  @override
  void initState() {
    super.initState();
    // The quote is read asynchronously, so it is never there yet.
    _viewModel.addListener(_finishIfNoQuote);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_finishIfNoQuote);
    super.dispose();
  }

  /// Moves on at once once it is known there is no quote today.
  void _finishIfNoQuote() {
    if (!_viewModel.loading && _viewModel.quote == null) _finish();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    widget.onDone();
  }

  @override
  Widget build(BuildContext context) {
    final quote = context.select<QuoteViewModel, Quote?>(
      (viewModel) => viewModel.quote,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        const _BlurredCube(),
        Scaffold(
          backgroundColor: Colors.transparent,
          body: GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Continue offers the same to a screen reader.
            excludeFromSemantics: true,
            onTap: _finish,
            child: SafeArea(
              child: _QuoteLayout(quote: quote, onContinue: _finish),
            ),
          ),
        ),
      ],
    );
  }
}

/// The cube, blurred and out of reach of taps and screen readers, behind
/// the quote.
class _BlurredCube extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    return const ExcludeSemantics(
      child: IgnorePointer(child: _Frosted(child: CubeView())),
    );
  }
}

/// [quote]'s card, if there is one, over Continue, centred and scrolling
/// when it does not fit.
class _QuoteLayout extends StatelessWidget {
  const new({required this.quote, required this.onContinue});

  final Quote? quote;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final quote = this.quote;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppTheme.sheetPadding),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: AppTheme.quoteCardMaxWidth,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (quote != null) _Entrance(child: _QuoteCard(quote)),
              const SizedBox(height: AppTheme.sheetPadding),
              PrimaryButton(
                onPressed: onContinue,
                child: Text(AppLocalizations.of(context).quoteContinue),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Blurs [child] as the backdrop of the daily quote is blurred.
class _Frosted extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ImageFiltered(
      imageFilter: ImageFilter.blur(
        sigmaX: AppTheme.quoteBackdropBlur,
        sigmaY: AppTheme.quoteBackdropBlur,
      ),
      child: child,
    );
  }
}

/// Fades [child] in, rising into place unless Reduce Motion is on.
class _Entrance extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: AppTheme.quoteCardEntrance,
      curve: Curves.easeOut,
      builder: (context, shown, child) => Opacity(
        opacity: shown,
        child: Transform.translate(
          offset: Offset(0, still ? 0 : (1 - shown) * AppTheme.quoteCardRise),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// The frosted-glass card holding [quote] and its author; a long-press
/// shares them.
class _QuoteCard extends StatelessWidget {
  const new(this.quote);

  final Quote quote;

  @override
  Widget build(BuildContext context) {
    final strings = AppLocalizations.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      container: true,
      excludeSemantics: true,
      label: strings.quoteSemantics(quote.text, quote.author),
      onLongPressHint: strings.quoteShareHint,
      onLongPress: () => _share(context),
      child: GestureDetector(
        excludeFromSemantics: true,
        onLongPress: () => _share(context),
        child: _GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(quote.text, style: textTheme.headlineSmall),
              const SizedBox(height: AppTheme.sheetPadding),
              Text(
                strings.quoteAuthor(quote.author),
                style: textTheme.bodyMedium?.copyWith(
                  color: AppTheme.textQuiet,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _share(BuildContext context) async {
    final strings = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null
        ? null
        : box.localToGlobal(Offset.zero) & box.size;
    final shared = await context.read<QuoteViewModel>().share(
      strings.quoteShareText(quote.text, quote.author),
      origin: origin,
    );
    if (!shared) {
      messenger.showSnackBar(SnackBar(content: Text(strings.quoteShareFailed)));
    }
  }
}

/// A frosted-glass card: rounded, blurring what is behind it, holding
/// [child].
class _GlassCard extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppTheme.cardRadius),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: AppTheme.quoteBackdropBlur,
          sigmaY: AppTheme.quoteBackdropBlur,
        ),
        child: ColoredBox(
          color: AppTheme.sheet.withValues(alpha: AppTheme.quoteCardOpacity),
          child: Padding(
            padding: const EdgeInsets.all(AppTheme.sheetPadding),
            child: child,
          ),
        ),
      ),
    );
  }
}
