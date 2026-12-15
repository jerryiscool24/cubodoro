import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Shows a screen over [child] each time [requests] fires: [show] pushes
/// it from this widget's context.
///
/// For a view model that asks for a screen it cannot open itself, such as
/// the settings sheet or the day recap.
class ShowOnRequest extends StatefulWidget {
  /// Listens to the stream [requests] reads from the context for as long as
  /// this widget is mounted.
  const new({
    required this.requests,
    required this.show,
    required this.child,
    super.key,
  });

  /// The requests to show the screen, read once from the context.
  final Stream<void> Function(BuildContext context) requests;

  /// Shows the screen from the context.
  final Future<void> Function(BuildContext context) show;

  /// What shows under the screen.
  final Widget child;

  @override
  State<ShowOnRequest> createState() => _ShowOnRequestState();
}

class _ShowOnRequestState extends State<ShowOnRequest> {
  late final StreamSubscription<void> _requests;

  @override
  void initState() {
    super.initState();
    _requests = widget.requests(context).listen((_) {
      if (mounted) unawaited(widget.show(context));
    });
  }

  @override
  void dispose() {
    unawaited(_requests.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
