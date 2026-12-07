import 'package:flutter/material.dart';

import '../../ui/theme.dart';
import '../../ui/widgets.dart';
import 'progress_store.dart';
import 'verse_bookmark_ui.dart';

const _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];
const _weekdays = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

String _date(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

/// "Reading progress": today's pages against the goal, the streak, the
/// khatam, the last 7 days, and the Translation's verse bookmarks.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  final store = ReadingProgressStore.instance;

  @override
  void initState() {
    super.initState();
    store.load();
  }

  Future<void> _pickGoal() async {
    final goal = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      builder: (c) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const ListTile(
                title: Text(
                  'Daily goal',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18),
                ),
              ),
              for (final g in kGoalPresets)
                ListTile(
                  leading: Icon(
                    g == store.dailyGoal
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    g == 0 ? 'Off' : '$g page${g == 1 ? '' : 's'} a day',
                  ),
                  subtitle: g == 0
                      ? null
                      : Text(goalLabel(g).split(' · ').skip(1).join(' · ')),
                  onTap: () => Navigator.pop(c, g),
                ),
            ],
          ),
        ),
      ),
    );
    if (goal != null) store.setDailyGoal(goal);
  }

  Future<void> _khatamMenu(String action) async {
    final complete = action == 'complete';
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(complete ? 'Khatam complete?' : 'Start a new khatam?'),
        content: Text(
          complete
              ? 'Counts this khatam as completed and starts a new one.'
              : 'Clears the pages read in this khatam, without counting it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c),
            child: const Text('CANCEL'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(complete ? 'COMPLETE' : 'RESET'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    complete ? store.completeKhatam() : store.resetKhatam();
  }

  @override
  Widget build(BuildContext context) {
    return FramedScaffold(
      title: 'Reading progress',
      showBanner: false,
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) => ListView(
          padding: EdgeInsets.zero,
          children: [
            _Card(child: _today()),
            _Card(child: _khatam()),
            _Card(child: _week()),
            const _Heading('Translation bookmarks'),
            const VerseBookmarkList(embedded: true),
          ],
        ),
      ),
    );
  }

  Widget _today() {
    final goal = store.dailyGoal;
    final today = store.todayPages;
    final streak = store.streak;
    return Row(
      children: [
        SizedBox(
          width: 92,
          height: 92,
          child: Stack(
            fit: StackFit.expand,
            children: [
              CircularProgressIndicator(
                value: goal > 0
                    ? (today / goal).clamp(0.0, 1.0)
                    : (today > 0 ? 1 : 0),
                strokeWidth: 9,
                backgroundColor: AppColors.light,
                color: store.goalMetToday
                    ? const Color(0xFF2E7D32)
                    : AppColors.primary,
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      goal > 0 ? '$today/$goal' : '$today',
                      key: const Key('progress-today'),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primaryDark,
                      ),
                    ),
                    const Text('pages', style: TextStyle(fontSize: 12)),
                  ],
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
              const Text(
                'Today',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.local_fire_department,
                    color: Color(0xFFE65100),
                    size: 20,
                  ),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(
                      'Streak: $streak day${streak == 1 ? '' : 's'}',
                      key: const Key('progress-streak'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              InkWell(
                onTap: _pickGoal,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.flag,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          goal > 0
                              ? 'Goal: $goal page${goal == 1 ? '' : 's'} a day'
                              : 'Set a daily goal',
                          style: const TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const Icon(
                        Icons.edit,
                        color: AppColors.primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _khatam() {
    final finish = store.estimatedFinish;
    final pct = (store.khatamFraction * 100);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Khatam',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: AppColors.primaryDark,
                ),
              ),
            ),
            Text(
              '${pct.toStringAsFixed(pct < 10 && pct > 0 ? 1 : 0)}%',
              key: const Key('progress-khatam-pct'),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Khatam options',
              icon: const Icon(Icons.more_vert, color: AppColors.primary),
              onSelected: _khatamMenu,
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'complete',
                  child: Text('Mark khatam complete'),
                ),
                PopupMenuItem(
                  value: 'reset',
                  child: Text('Start a new khatam'),
                ),
              ],
            ),
          ],
        ),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: store.khatamFraction,
            minHeight: 10,
            backgroundColor: AppColors.light,
            color: AppColors.primary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '${store.khatamRead} of $kMushafPages pages read · '
          '${store.pagesLeft} left',
        ),
        Text('Started ${_date(store.khatamStarted)}'),
        Text(
          finish == null
              ? 'Read a few pages to see an estimated finish date.'
              : 'At ${store.dailyAverage.toStringAsFixed(1)} pages a day: '
                    'finish around ${_date(finish)}',
        ),
        Text(
          'Khatams completed: ${store.khatamsCompleted}',
          key: const Key('progress-khatams'),
        ),
      ],
    );
  }

  Widget _week() {
    final days = store.lastDays(7);
    final goal = store.dailyGoal;
    final maxV = days.fold<int>(goal, (m, d) => d.$2 > m ? d.$2 : m);
    const barMax = 90.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Last 7 days',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: AppColors.primaryDark,
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: barMax + 40,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final (day, n) in days)
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text('$n', style: const TextStyle(fontSize: 12)),
                      const SizedBox(height: 2),
                      Container(
                        width: 22,
                        height: maxV == 0
                            ? 2
                            : (n / maxV * barMax).clamp(2.0, barMax),
                        decoration: BoxDecoration(
                          color: goal > 0 && n >= goal
                              ? const Color(0xFF2E7D32)
                              : AppColors.primary,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(3),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        _weekdays[day.weekday - 1],
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;
  const _Card({required this.child});

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(4),
      border: Border.all(color: AppColors.separator),
    ),
    child: child,
  );
}

class _Heading extends StatelessWidget {
  final String text;
  const _Heading(this.text);

  @override
  Widget build(BuildContext context) => Container(
    color: AppColors.primaryDark,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    child: Text(
      text,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 16,
        fontWeight: FontWeight.w600,
      ),
    ),
  );
}
