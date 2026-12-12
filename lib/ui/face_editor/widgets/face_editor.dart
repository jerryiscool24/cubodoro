import 'package:cubodoro/data/repositories/faces_repository.dart';
import 'package:cubodoro/domain/models/face.dart';
import 'package:cubodoro/domain/models/face_kind.dart';
import 'package:cubodoro/domain/models/face_problem.dart';
import 'package:cubodoro/l10n/app_localizations.dart';
import 'package:cubodoro/ui/core/theme.dart';
import 'package:cubodoro/ui/face_editor/view_models/face_editor_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// The back of a duration face: edits its minutes, label, ring colour and
/// kind through its own [FaceEditorViewModel].
///
/// Calls [onDone] with the stored face once saved, or with null on cancel.
/// Its text scales with the system text size, scrolling within the face
/// when it no longer fits, and every control is at least 48 x 48.
class FaceEditor extends StatelessWidget {
  /// Creates an editor for [face] on a cube of edge [size].
  const new({
    required this.face,
    required this.size,
    required this.onDone,
    super.key,
  });

  /// The face being edited.
  final Face face;

  /// The cube's edge in logical px.
  final double size;

  /// Called with the saved face, or null if editing was cancelled.
  final ValueChanged<Face?> onDone;

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider<FaceEditorViewModel>(
        create: (context) => FaceEditorViewModel(
          face: face,
          facesRepository: context.read<FacesRepository>(),
        ),
        child: Material(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: AppTheme.faceRadius(size),
          clipBehavior: Clip.antiAlias,
          child: SizedBox.square(
            dimension: size,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(size * AppTheme.faceRingInsetFraction),
              child: _EditorFields(onDone: onDone),
            ),
          ),
        ),
      );
}

class _EditorFields extends StatelessWidget {
  const new({required this.onDone});

  final ValueChanged<Face?> onDone;

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<FaceEditorViewModel>();
    final strings = AppLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _MinutesField(),
        const _LabelField(),
        Text(strings.editorRingColour, style: theme.textTheme.labelLarge),
        const _ColourChoices(),
        const SizedBox(height: 8),
        SegmentedButton<FaceKind>(
          segments: [
            ButtonSegment(
              value: FaceKind.focus,
              label: Text(strings.editorKindFocus),
            ),
            ButtonSegment(
              value: FaceKind.breakTime,
              label: Text(strings.editorKindBreak),
            ),
          ],
          selected: {editor.draft.kind},
          onSelectionChanged: (kinds) => editor.setKind(kinds.single),
        ),
        if (editor.saveFailed)
          Text(
            strings.editorSaveFailed,
            style: TextStyle(color: theme.colorScheme.error),
          ),
        OverflowBar(
          alignment: MainAxisAlignment.end,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => onDone(null),
              child: Text(strings.editorCancel),
            ),
            FilledButton(
              onPressed: editor.canSave ? () => _save(editor) : null,
              child: Text(strings.editorSave),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _save(FaceEditorViewModel editor) async {
    final saved = await editor.save();
    if (saved != null) onDone(saved);
  }
}

/// The label, kept in step with the draft when the view model changes it
/// (a label naming the minutes follows them).
class _LabelField extends StatefulWidget {
  const new();

  @override
  State<_LabelField> createState() => _LabelFieldState();
}

class _LabelFieldState extends State<_LabelField> {
  late final TextEditingController _controller = TextEditingController(
    text: context.read<FaceEditorViewModel>().draft.label,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<FaceEditorViewModel>();
    final strings = AppLocalizations.of(context);
    final label = editor.draft.label;
    if (_controller.text != label) {
      _controller.value = TextEditingValue(
        text: label,
        selection: TextSelection.collapsed(offset: label.length),
      );
    }
    return TextField(
      controller: _controller,
      maxLength: Face.maxLabelLength,
      decoration: InputDecoration(
        labelText: strings.editorLabel,
        errorText: editor.problems.contains(FaceProblem.label)
            ? strings.editorLabelInvalid
            : null,
      ),
      onChanged: editor.setLabel,
    );
  }
}

/// The minutes, with buttons a minute shorter and longer and a slider over
/// the whole range.
class _MinutesField extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<FaceEditorViewModel>();
    final strings = AppLocalizations.of(context);
    final minutes = editor.draft.minutes;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton(
              tooltip: strings.editorShorter,
              onPressed: minutes > Face.minMinutes
                  ? () => editor.stepMinutes(-1)
                  : null,
              icon: const Icon(Icons.remove),
            ),
            Flexible(
              child: Text(
                strings.editorMinutes(minutes),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton(
              tooltip: strings.editorLonger,
              onPressed: minutes < Face.maxMinutes
                  ? () => editor.stepMinutes(1)
                  : null,
              icon: const Icon(Icons.add),
            ),
          ],
        ),
        Slider(
          value: minutes.toDouble(),
          min: Face.minMinutes.toDouble(),
          max: Face.maxMinutes.toDouble(),
          divisions: Face.maxMinutes - Face.minMinutes,
          label: strings.editorMinutes(minutes),
          onChanged: (value) => editor.setMinutes(value.round()),
        ),
      ],
    );
  }
}

/// One 48 x 48 swatch per palette colour; the chosen one carries a tick,
/// so the choice does not rest on colour alone.
class _ColourChoices extends StatelessWidget {
  const new();

  static const double _target = 48;

  @override
  Widget build(BuildContext context) {
    final editor = context.watch<FaceEditorViewModel>();
    final strings = AppLocalizations.of(context);
    const palette = Face.palette;
    return Wrap(
      children: [
        for (final (index, colour) in palette.indexed)
          Semantics(
            button: true,
            selected: colour == editor.draft.ringColor,
            label: strings.editorColourOption(index + 1, palette.length),
            excludeSemantics: true,
            onTap: () => editor.setRingColor(colour),
            child: InkResponse(
              onTap: () => editor.setRingColor(colour),
              child: SizedBox.square(
                dimension: _target,
                child: Center(
                  child: CircleAvatar(
                    radius: _target * 0.35,
                    backgroundColor: Color(colour),
                    child: colour == editor.draft.ringColor
                        ? const Icon(Icons.check, color: Colors.white)
                        : null,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
