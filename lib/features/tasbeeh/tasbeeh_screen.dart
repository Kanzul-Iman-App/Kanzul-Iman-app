import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../data/app_state.dart';
import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'tasbeeh_store.dart';

/// Digital tasbeeh: tap anywhere on the lower area to count.
class TasbeehScreen extends StatefulWidget {
  const TasbeehScreen({super.key});

  @override
  State<TasbeehScreen> createState() => _TasbeehScreenState();
}

class _TasbeehScreenState extends State<TasbeehScreen>
    with SingleTickerProviderStateMixin {
  final store = TasbeehStore.instance;
  late final AnimationController _flash = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 450));
  String? _flashText;

  @override
  void dispose() {
    _flash.dispose();
    super.dispose();
  }

  void _tap() {
    final name = store.active.name;
    final r = store.increment();
    if (r == TapResult.counted) {
      if (store.vibrate) HapticFeedback.lightImpact();
      return;
    }
    if (store.vibrate) HapticFeedback.heavyImpact();
    setState(() => _flashText = r == TapResult.sequenceComplete
        ? 'Tasbeeh-e-Fatima complete'
        : '$name: round complete');
    _flash.forward(from: 0);
  }

  void _undo() {
    store.decrement();
    if (store.vibrate) HapticFeedback.selectionClick();
  }

  Future<void> _confirmReset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset counter?'),
        content: Text(store.fatimaMode
            ? 'Start Tasbeeh-e-Fatima again from the beginning.'
            : 'Set the count of ${store.active.name} back to 0.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('CANCEL')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('RESET')),
        ],
      ),
    );
    if (ok == true) store.resetCurrent();
  }

  void _openPicker() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const TasbeehPickerSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: 'Tasbeeh',
      showBanner: false,
      actions: [
        ListenableBuilder(
          listenable: store,
          builder: (context, _) => IconButton(
            tooltip: store.vibrate ? 'Vibration on' : 'Vibration off',
            icon: Icon(store.vibrate ? Icons.vibration : Icons.mobile_off),
            onPressed: () => store.setVibrate(!store.vibrate),
          ),
        ),
        IconButton(
          tooltip: 'Counters',
          icon: const Icon(Icons.format_list_bulleted),
          onPressed: _openPicker,
        ),
      ],
      child: ListenableBuilder(
        listenable: Listenable.merge([store, AppState.instance]),
        builder: (context, _) {
          final night = AppState.instance.nightMode;
          final c = store.active;
          final target = store.activeTarget;
          return Column(children: [
            _Header(
              store: store,
              night: night,
              onPick: _openPicker,
            ),
            const SizedBox(height: 8),
            Expanded(
              child: GestureDetector(
                key: const ValueKey('tasbeeh-tap'),
                behavior: HitTestBehavior.opaque,
                onTap: _tap,
                child: Stack(alignment: Alignment.center, children: [
                  _CounterDial(
                    count: c.count,
                    target: target,
                    rounds: c.rounds,
                    night: night,
                  ),
                  IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _flash,
                      builder: (context, _) {
                        final v = _flash.isAnimating
                            ? math.sin(_flash.value * math.pi)
                            : 0.0;
                        if (v == 0) return const SizedBox.expand();
                        return Container(
                          color: Colors.amber.withValues(alpha: 0.35 * v),
                          alignment: Alignment.topCenter,
                          padding: const EdgeInsets.only(top: 8),
                          child: Opacity(
                            opacity: v,
                            child: Text(_flashText ?? '',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.black87,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w600)),
                          ),
                        );
                      },
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.undo,
                  label: 'Undo',
                  onTap: c.count > 0 ? _undo : null,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.restart_alt,
                  label: 'Reset',
                  onTap: _confirmReset,
                ),
              ),
            ]),
          ]);
        },
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final TasbeehStore store;
  final bool night;
  final VoidCallback onPick;
  const _Header(
      {required this.store, required this.night, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final c = store.active;
    return Material(
      color: night ? const Color(0xFF1B1B1B) : AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        onTap: onPick,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
          child: Column(children: [
            if (c.arabic.isNotEmpty)
              Text(c.arabic,
                  textAlign: TextAlign.center,
                  textDirection: TextDirection.rtl,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      height: 1.5,
                      fontFamilyFallback: [kArabicFallbackFamily])),
            Text(c.name,
                key: const ValueKey('tasbeeh-name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 4),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                Text('Today: ${store.todayCount}',
                    style: const TextStyle(
                        color: AppColors.subtitle,
                        fontSize: 13.5,
                        fontStyle: FontStyle.italic)),
                FilterChip(
                  key: const ValueKey('tasbeeh-fatima'),
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  label: Text(store.fatimaMode
                      ? 'Tasbeeh-e-Fatima ${store.fatimaStep + 1}/3'
                      : 'Tasbeeh-e-Fatima'),
                  selected: store.fatimaMode,
                  onSelected: store.setFatimaMode,
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }
}

class _CounterDial extends StatelessWidget {
  final int count, target, rounds;
  final bool night;
  const _CounterDial(
      {required this.count,
      required this.target,
      required this.rounds,
      required this.night});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final size = math.max(
          80.0, math.min(box.maxWidth, box.maxHeight) - 12);
      final progress = target > 0 ? count / target : 0.0;
      return SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(
            progress: progress,
            fill: night ? const Color(0xFF1B1B1B) : AppColors.primary,
            track: night ? Colors.white12 : AppColors.primaryDark,
            ring: night ? const Color(0xFF8AB4F8) : Colors.white,
          ),
          child: Center(
            child: FittedBox(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$count',
                      key: const ValueKey('tasbeeh-count'),
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 64,
                          fontWeight: FontWeight.w300)),
                  Text(target > 0 ? '/ $target' : 'No target',
                      style: const TextStyle(
                          color: AppColors.subtitle, fontSize: 18)),
                  const SizedBox(height: 4),
                  Text('Rounds: $rounds',
                      style: const TextStyle(
                          color: AppColors.subtitle,
                          fontSize: 14,
                          fontStyle: FontStyle.italic)),
                  const SizedBox(height: 6),
                  const Text('Tap to count',
                      style: TextStyle(color: Colors.white54, fontSize: 12)),
                ]),
              ),
            ),
          ),
        ),
      );
    });
  }
}

class _RingPainter extends CustomPainter {
  final double progress;
  final Color fill, track, ring;
  const _RingPainter(
      {required this.progress,
      required this.fill,
      required this.track,
      required this.ring});

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(
        c + const Offset(0, 2), r, Paint()..color = Colors.black26);
    canvas.drawCircle(c, r, Paint()..color = fill);
    const w = 9.0;
    final rect = Rect.fromCircle(center: c, radius: r - w);
    canvas.drawArc(
        rect,
        0,
        math.pi * 2,
        false,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = w);
    if (progress > 0) {
      canvas.drawArc(
          rect,
          -math.pi / 2,
          math.pi * 2 * progress.clamp(0.0, 1.0),
          false,
          Paint()
            ..color = ring
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.round
            ..strokeWidth = w);
    }
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.progress != progress ||
      old.fill != fill ||
      old.track != track ||
      old.ring != ring;
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  const _ActionButton(
      {required this.icon, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? Colors.white38 : Colors.white;
    return Material(
      color: AppColors.primary,
      elevation: 2,
      borderRadius: BorderRadius.circular(3),
      child: InkWell(
        borderRadius: BorderRadius.circular(3),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(width: 6),
            Text(label, style: TextStyle(color: color, fontSize: 15)),
          ]),
        ),
      ),
    );
  }
}

/// Bottom sheet listing the counters: pick one, add, edit or delete.
class TasbeehPickerSheet extends StatelessWidget {
  const TasbeehPickerSheet({super.key});

  Future<void> _editDialog(BuildContext context, [TasbeehCounter? c]) async {
    final res = await showDialog<(String, String, int)>(
      context: context,
      builder: (_) => _CounterDialog(counter: c),
    );
    if (res == null) return;
    final store = TasbeehStore.instance;
    if (c == null) {
      store.add(name: res.$1, arabic: res.$2, target: res.$3);
    } else {
      store.edit(c.id, name: res.$1, arabic: res.$2, target: res.$3);
    }
  }

  Future<void> _delete(BuildContext context, TasbeehCounter c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete counter?'),
        content: Text('Delete "${c.name}" and its counts?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('CANCEL')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('DELETE')),
        ],
      ),
    );
    if (ok == true) TasbeehStore.instance.delete(c.id);
  }

  @override
  Widget build(BuildContext context) {
    final store = TasbeehStore.instance;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.8),
        child: ListenableBuilder(
          listenable: store,
          builder: (context, _) {
            final list = store.counters;
            final activeId = store.fatimaMode ? null : store.active.id;
            return Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                color: AppColors.primary,
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Row(children: [
                  const Expanded(
                    child: Text('Counters',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w500)),
                  ),
                  TextButton.icon(
                    key: const ValueKey('tasbeeh-add'),
                    onPressed: () => _editDialog(context),
                    icon: const Icon(Icons.add, color: Colors.white),
                    label: const Text('ADD',
                        style: TextStyle(color: Colors.white)),
                  ),
                ]),
              ),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: list.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final c = list[i];
                    final selected = c.id == activeId;
                    return ListTile(
                      selected: selected,
                      leading: Icon(selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked),
                      title: Row(children: [
                        Expanded(
                          child: Text(c.name,
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                        ),
                        if (c.arabic.isNotEmpty)
                          Flexible(
                            child: Text(c.arabic,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textDirection: TextDirection.rtl,
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontFamilyFallback: [
                                      kArabicFallbackFamily
                                    ])),
                          ),
                      ]),
                      subtitle: Text(
                          '${c.hasTarget ? '${c.count} / ${c.target}' : '${c.count}'}'
                          ' · rounds ${c.rounds} · total ${c.total}'),
                      trailing: c.preset
                          ? null
                          : Row(mainAxisSize: MainAxisSize.min, children: [
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit),
                                onPressed: () => _editDialog(context, c),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline),
                                onPressed: () => _delete(context, c),
                              ),
                            ]),
                      onTap: () {
                        store.select(c.id);
                        Navigator.pop(context);
                      },
                    );
                  },
                ),
              ),
            ]);
          },
        ),
      ),
    );
  }
}

class _CounterDialog extends StatefulWidget {
  final TasbeehCounter? counter;
  const _CounterDialog({this.counter});

  @override
  State<_CounterDialog> createState() => _CounterDialogState();
}

class _CounterDialogState extends State<_CounterDialog> {
  late final _name = TextEditingController(text: widget.counter?.name ?? '');
  late final _arabic =
      TextEditingController(text: widget.counter?.arabic ?? '');
  late final _target = TextEditingController(
      text: widget.counter == null ? '100' : '${widget.counter!.target}');
  String? _nameError, _targetError;

  @override
  void dispose() {
    _name.dispose();
    _arabic.dispose();
    _target.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _name.text.trim();
    final t = _target.text.trim();
    final target = t.isEmpty ? 0 : int.tryParse(t);
    setState(() {
      _nameError = name.isEmpty ? 'Enter a name' : null;
      _targetError = target == null || target < 0 || target > 1000000
          ? 'Enter a number (0 = no target)'
          : null;
    });
    if (_nameError != null || _targetError != null) return;
    Navigator.pop(context, (name, _arabic.text.trim(), target!));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.counter == null ? 'New counter' : 'Edit counter'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const ValueKey('tasbeeh-field-name'),
            controller: _name,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            decoration:
                InputDecoration(labelText: 'Name', errorText: _nameError),
          ),
          TextField(
            key: const ValueKey('tasbeeh-field-arabic'),
            controller: _arabic,
            textDirection: TextDirection.rtl,
            decoration: const InputDecoration(labelText: 'Arabic (optional)'),
          ),
          TextField(
            key: const ValueKey('tasbeeh-field-target'),
            controller: _target,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: InputDecoration(
                labelText: 'Target',
                helperText: '0 = no target',
                errorText: _targetError),
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL')),
        TextButton(onPressed: _submit, child: const Text('SAVE')),
      ],
    );
  }
}
