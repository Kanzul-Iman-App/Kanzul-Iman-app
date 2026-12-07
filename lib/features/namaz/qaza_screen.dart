import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'namaz_tracker_screen.dart' show BlueListPanel;
import 'qaza_calculator.dart';
import 'qaza_form.dart';
import 'qaza_store.dart';

/// Qaza Umri: estimate the prayers and fasts owed from past years and track
/// making them up.
class QazaScreen extends StatefulWidget {
  const QazaScreen({super.key});

  @override
  State<QazaScreen> createState() => _QazaScreenState();
}

class _QazaScreenState extends State<QazaScreen> {
  final store = QazaStore.instance;

  @override
  void initState() {
    super.initState();
    if (!store.loaded) {
      store.ensureLoaded().then((_) {
        if (mounted) setState(() {});
      });
    }
  }

  Future<void> _calculate() async {
    final e = await Navigator.push<QazaEstimate>(
      context,
      MaterialPageRoute(
        builder: (_) => QazaCalculatorScreen(today: store.today, lunarYears: true),
      ),
    );
    if (e != null) store.setPlanFromEstimate(e);
  }

  Future<void> _edit({required bool fresh}) async {
    final r = await Navigator.push<QazaManualPlan>(
      context,
      MaterialPageRoute(
        builder: (_) => QazaEditScreen(
          title: fresh ? 'Enter counts' : 'Edit plan',
          counts: fresh
              ? const {}
              : {for (final p in QazaPrayer.values) p: store.initial(p)},
          fasts: fresh ? 0 : store.fasts,
        ),
      ),
    );
    if (r != null) {
      store.setPlan(r.counts, fasts: r.fasts, keepProgress: !fresh);
    }
  }

  Future<void> _reset() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset Qaza plan?'),
        content: const Text(
          'This removes your Qaza Umri plan and everything marked as made up.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          TextButton(
            key: const ValueKey('qaza-reset-confirm'),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('RESET'),
          ),
        ],
      ),
    );
    if (ok == true) store.reset();
  }

  void _snack(String text, VoidCallback undo) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text),
          duration: const Duration(seconds: 3),
          action: SnackBarAction(label: 'UNDO', onPressed: undo),
        ),
      );
  }

  void _plus(QazaPrayer p) {
    if (store.markMadeUp(p)) {
      _snack('${p.nameEn}: one qaza made up', () => store.undoMadeUp(p));
    }
  }

  void _minus(QazaPrayer p) {
    if (store.undoMadeUp(p)) {
      _snack('${p.nameEn}: one taken back', () => store.markMadeUp(p));
    }
  }

  void _day() {
    final marked = store.markDayMadeUp();
    if (marked.isEmpty) return;
    _snack('One day of qaza made up', () {
      for (final p in marked) {
        store.undoMadeUp(p);
      }
    });
  }

  void _fastPlus() {
    if (store.markFastMadeUp()) {
      _snack('One fast made up', store.undoFastMadeUp);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: store,
      builder: (context, _) => FramedScaffold(
        title: 'Qaza Umri',
        showBanner: false,
        actions: store.hasPlan
            ? [
                IconButton(
                  tooltip: 'Edit plan',
                  icon: const Icon(Icons.edit),
                  onPressed: () => _edit(fresh: false),
                ),
                IconButton(
                  tooltip: 'Reset',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: _reset,
                ),
              ]
            : null,
        child: !store.loaded
            ? const Center(child: CircularProgressIndicator())
            : store.hasPlan
            ? _plan()
            : _intro(),
      ),
    );
  }

  Widget _intro() {
    return ListView(
      padding: const EdgeInsets.all(4),
      children: [
        const QazaCard(
          title: 'What is Qaza Umri?',
          children: [
            Text(
              'Prayers that became fard after bulugh (adulthood) but were not '
              'prayed remain owed and should be made up. For each missed day a '
              'Hanafi makes up six: the five fard prayers and Witr (wajib). '
              'Missed Ramadan fasts are made up too.\n\n'
              'Estimate your count with the calculator, or enter it yourself if '
              'you already know it.',
            ),
            SizedBox(height: 6),
            Text(
              'Ask a scholar for your specific case.',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ],
        ),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const ValueKey('qaza-calculate'),
            icon: const Icon(Icons.calculate),
            label: const Text('CALCULATE'),
            onPressed: _calculate,
          ),
        ),
        const SizedBox(height: 6),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            key: const ValueKey('qaza-manual'),
            style: OutlinedButton.styleFrom(backgroundColor: Colors.white),
            icon: const Icon(Icons.edit),
            label: const Text('ENTER COUNTS MANUALLY'),
            onPressed: () => _edit(fresh: true),
          ),
        ),
      ],
    );
  }

  Widget _plan() {
    final total = store.totalInitial;
    final done = store.totalMadeUp;
    final pct = (store.progress * 100).floor();
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        QazaCard(
          children: [
            Row(
              children: [
                SizedBox(
                  width: 104,
                  height: 104,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CircularProgressIndicator(
                        value: store.progress,
                        strokeWidth: 10,
                        color: AppColors.primary,
                        backgroundColor: AppColors.light,
                      ),
                      Center(
                        child: Text(
                          '$pct%',
                          key: const ValueKey('qaza-percent'),
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 22,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${qazaFormatCount(done)} of ${qazaFormatCount(total)} made up',
                        key: const ValueKey('qaza-total'),
                        style: const TextStyle(
                          color: AppColors.primaryDark,
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${qazaFormatCount(store.totalRemaining)} prayers remaining',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Today: ${store.madeUpOn(store.today)} · '
                        'This week: ${store.thisWeek}',
                        key: const ValueKey('qaza-week'),
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        BlueListPanel(
          children: [
            for (final p in QazaPrayer.values)
              _QazaRow(
                prayer: p,
                remaining: store.remaining(p),
                initial: store.initial(p),
                onPlus: () => _plus(p),
                onMinus: () => _minus(p),
              ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const ValueKey('qaza-day'),
            icon: const Icon(Icons.done_all),
            label: const Text('MADE UP ONE FULL DAY'),
            onPressed: store.totalRemaining == 0 ? null : _day,
          ),
        ),
        const SizedBox(height: 10),
        if (store.fasts > 0)
          QazaCard(
            title: 'Fasts (Roza)',
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${qazaFormatCount(store.fastsRemaining)} remaining of '
                      '${qazaFormatCount(store.fasts)}',
                      key: const ValueKey('qaza-fasts-remaining'),
                    ),
                  ),
                  _PlusButton(
                    key: const ValueKey('qaza-plus-fasts'),
                    dark: false,
                    onTap: store.fastsRemaining == 0 ? null : _fastPlus,
                    onLongPress: () {
                      if (store.undoFastMadeUp()) {
                        _snack(
                          'One fast taken back',
                          () => store.markFastMadeUp(),
                        );
                      }
                    },
                  ),
                ],
              ),
            ],
          ),
        const QazaCard(
          title: 'Tips',
          children: [
            Text(
              'A common practice is to pray one qaza with each daily prayer. '
              'For the intention, one may intend "the first Fajr I missed" '
              '(or "the last"), and so on for each prayer.\n\n'
              'Tap +1 after praying one; long-press to take one back. '
              'Ask a scholar for your specific case.',
              style: TextStyle(fontSize: 13.5),
            ),
          ],
        ),
      ],
    );
  }
}

class _QazaRow extends StatelessWidget {
  final QazaPrayer prayer;
  final int remaining, initial;
  final VoidCallback onPlus, onMinus;
  const _QazaRow({
    required this.prayer,
    required this.remaining,
    required this.initial,
    required this.onPlus,
    required this.onMinus,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.primary,
      child: Container(
        decoration: const BoxDecoration(
          border: Border.symmetric(
            vertical: BorderSide(color: AppColors.tileBorder, width: 2),
          ),
        ),
        padding: const EdgeInsets.fromLTRB(8, 6, 6, 6),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        prayer.nameEn,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        prayer.nameAr,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    remaining == 0 && initial > 0
                        ? 'All made up. Alhamdulillah!'
                        : '${qazaFormatCount(remaining)} remaining of '
                              '${qazaFormatCount(initial)}',
                    key: ValueKey('qaza-remaining-${prayer.name}'),
                    style: const TextStyle(
                      color: AppColors.subtitle,
                      fontSize: 13.5,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ),
            ),
            _PlusButton(
              key: ValueKey('qaza-plus-${prayer.name}'),
              onTap: remaining == 0 ? null : onPlus,
              onLongPress: onMinus,
            ),
          ],
        ),
      ),
    );
  }
}

/// Big round "+1" button; long-press takes one back.
class _PlusButton extends StatelessWidget {
  final VoidCallback? onTap;
  final VoidCallback onLongPress;
  final bool dark;
  const _PlusButton({
    super.key,
    required this.onTap,
    required this.onLongPress,
    this.dark = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    final fg = dark ? Colors.white : AppColors.primary;
    return Tooltip(
      message: 'Made up one (long-press to undo)',
      child: Material(
        color: enabled
            ? (dark ? AppColors.fab : AppColors.light)
            : Colors.transparent,
        shape: CircleBorder(
          side: BorderSide(
            color: enabled ? fg : fg.withValues(alpha: 0.4),
            width: 1.6,
          ),
        ),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          onLongPress: onLongPress,
          child: SizedBox(
            width: 52,
            height: 52,
            child: Center(
              child: Text(
                '+1',
                style: TextStyle(
                  color: enabled ? fg : fg.withValues(alpha: 0.4),
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
