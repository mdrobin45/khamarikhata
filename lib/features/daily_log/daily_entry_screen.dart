import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// One screen for the day's deaths, feed, eggs and notes
/// (design: DailyEntry.html). Opening a day that already has an entry edits it.
class DailyEntryScreen extends ConsumerStatefulWidget {
  const DailyEntryScreen({super.key, this.batchId, this.date});
  final String? batchId;
  final DateTime? date;

  @override
  ConsumerState<DailyEntryScreen> createState() => _DailyEntryScreenState();
}

class _DailyEntryScreenState extends ConsumerState<DailyEntryScreen> {
  String? _batchId;
  late DateTime _date;
  DailyLog? _existing;
  bool _loading = false;
  bool _saving = false;

  int _deaths = 0;
  String? _reason;
  String? _feedType;
  bool _feedInBags = false;

  final _deathsCtrl = TextEditingController(text: '0');
  final _culls = TextEditingController();
  final _feed = TextEditingController();
  final _eggs = TextEditingController();
  final _broken = TextEditingController();
  final _weight = TextEditingController();
  final _water = TextEditingController();
  final _temp = TextEditingController();
  final _notes = TextEditingController();

  double? _yesterdayFeedKg;

  @override
  void initState() {
    super.initState();
    _date = dateOnly(widget.date ?? DateTime.now());
    _batchId = widget.batchId;
    if (_batchId != null) _load();
  }

  @override
  void dispose() {
    for (final c in [_deathsCtrl, _culls, _feed, _eggs, _broken, _weight, _water, _temp, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  String _numText(num? v) {
    if (v == null || v == 0) return '';
    return v == v.roundToDouble() ? v.round().toString() : v.toString();
  }

  /// Loads the entry for the chosen batch and day, if one exists.
  Future<void> _load() async {
    final id = _batchId;
    if (id == null) return;
    setState(() => _loading = true);
    final repo = ref.read(logRepoProvider);
    final log = await repo.forDay(id, _date);
    final yesterday = await repo.forDay(id, _date.subtract(const Duration(days: 1)));
    if (!mounted) return;
    setState(() {
      _loading = false;
      _existing = log;
      _yesterdayFeedKg = yesterday?.feedKg;
      _deaths = log?.deaths ?? 0;
      _deathsCtrl.text = _deaths.toString();
      _reason = log?.deathReason;
      _feedType = log?.feedType ?? yesterday?.feedType ?? _feedType;
      _feedInBags = false;
      _culls.text = _numText(log?.culls);
      _feed.text = _numText(log?.feedKg);
      _eggs.text = _numText(log?.eggsCollected);
      _broken.text = _numText(log?.eggsBroken);
      _weight.text = _numText(log?.avgWeightG);
      _water.text = _numText(log?.waterL);
      _temp.text = _numText(log?.temperature);
      _notes.text = log?.notes ?? '';
    });
  }

  void _setDeaths(int v) {
    setState(() {
      _deaths = v < 0 ? 0 : v;
      _deathsCtrl.text = _deaths.toString();
      if (_deaths == 0) _reason = null;
    });
  }

  double _feedKg(double bagKg) {
    final v = parseBnNum(_feed.text) ?? 0;
    return _feedInBags ? v * bagKg : v;
  }

  Future<void> _save(Batch batch, double bagKg) async {
    final eggs = parseBnInt(_eggs.text) ?? 0;
    final broken = parseBnInt(_broken.text) ?? 0;
    if (broken > eggs && eggs > 0) {
      return showToast(context, 'ভাঙা ডিম মোট ডিমের চেয়ে বেশি হতে পারে না');
    }
    if (_deaths > 0 && _reason == null) {
      return showToast(context, 'মৃত্যুর কারণ বাছাই করুন');
    }
    setState(() => _saving = true);
    final log = DailyLog(
      id: _existing?.id ?? newId(),
      createdAt: _existing?.createdAt,
      batchId: batch.id,
      date: _date,
      deaths: _deaths,
      deathReason: _reason,
      culls: parseBnInt(_culls.text) ?? 0,
      feedKg: _feedKg(bagKg),
      feedType: _feedType,
      waterL: parseBnNum(_water.text),
      eggsCollected: eggs,
      eggsBroken: broken,
      avgWeightG: parseBnNum(_weight.text),
      temperature: parseBnNum(_temp.text),
      notes: _notes.text,
    );
    await ref.read(logRepoProvider).save(log);

    // Remember the first egg date for layers.
    if (eggs > 0 && batch.birdType.eggs && batch.firstEggDate == null) {
      await ref.read(batchRepoProvider).update(batch.copyWith(firstEggDate: _date));
    }
    if (!mounted) return;
    showToast(context, 'সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final batches = ref.watch(batchesProvider).valueOrNull ?? const <Batch>[];
    final active = batches.where((b) => b.isActive).toList();
    final bagKg = ref.watch(sessionProvider).bagKg;

    // With exactly one active batch, pick it automatically.
    if (_batchId == null && active.length == 1) {
      _batchId = active.first.id;
      WidgetsBinding.instance.addPostFrameCallback((_) => _load());
    }

    final batch = batches.where((b) => b.id == _batchId).firstOrNull;
    final stats = _batchId == null ? null : ref.watch(batchStatsProvider(_batchId!)).valueOrNull;

    return Scaffold(
      appBar: const GreenBar(title: 'দৈনিক এন্ট্রি', actions: [OfflineBadge()]),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Batch selector
          KCard(
            padding: const EdgeInsets.all(12),
            onTap: () async {
              final id = await pickBatch(context, batches: batches, selectedId: _batchId);
              if (id != null && id != _batchId) {
                setState(() => _batchId = id);
                await _load();
              }
            },
            child: Row(children: [
              if (batch != null) PicTile(batch.birdType.asset, size: 56) else const Sq(icon: Icons.flutter_dash),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('ব্যাচ', style: AppFonts.muted(size: 13)),
                  Text(batch?.name ?? 'ব্যাচ বাছাই করুন', style: AppFonts.heading(size: 21)),
                ]),
              ),
              const Icon(Icons.keyboard_arrow_down, color: AppColors.text, size: 28),
            ]),
          ),
          const SizedBox(height: 12),

          // Date
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.yellowToday,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE9C94A), width: 1.5),
            ),
            child: Row(children: [
              const Icon(Icons.calendar_today_outlined, color: AppColors.text),
              const SizedBox(width: 10),
              Expanded(child: Text(bnDayHeader(_date), style: AppFonts.body(weight: FontWeight.w700))),
              KButton(
                label: 'বদলান',
                small: true,
                onPressed: () async {
                  final d = await pickPastDate(context, _date, first: batch?.startDate);
                  if (d != null && !isSameDay(d, _date)) {
                    setState(() => _date = dateOnly(d));
                    await _load();
                  }
                },
              ),
            ]),
          ),
          if (_existing != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              const Icon(Icons.edit_outlined, size: 18, color: AppColors.textSub),
              const SizedBox(width: 6),
              Expanded(child: Text('এই দিনের এন্ট্রি আগে দেওয়া আছে, এডিট করছেন', style: AppFonts.muted(size: 13))),
            ]),
          ],
          const SizedBox(height: 12),

          if (batch == null)
            const EmptyState(asset: 'assets/svg/hen-broiler.svg', title: 'আগে একটি ব্যাচ বাছাই করুন')
          else if (_loading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator(color: AppColors.green)),
            )
          else ...[
            _deathCard(stats?.alive),
            const SizedBox(height: 12),
            _feedCard(bagKg),
            if (batch.birdType.eggs) ...[
              const SizedBox(height: 12),
              _eggCard(stats?.alive ?? 0),
            ],
            const SizedBox(height: 12),
            KCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              child: Column(children: [
                if (batch.birdType.meat)
                  FormRow(
                    icon: Icons.monitor_weight_outlined,
                    label: 'গড় ওজন',
                    sub: 'ঐচ্ছিক',
                    labelWidth: 120,
                    child: KInput(controller: _weight, number: true, suffix: 'গ্রাম'),
                  ),
                FormRow(
                  icon: Icons.water_drop_outlined,
                  label: 'পানি',
                  labelWidth: 120,
                  child: KInput(controller: _water, number: true, suffix: 'লিটার'),
                ),
                FormRow(
                  icon: Icons.thermostat_outlined,
                  label: 'তাপমাত্রা',
                  labelWidth: 120,
                  child: KInput(controller: _temp, number: true, suffix: '°C'),
                ),
                FormRow(
                  icon: Icons.edit_outlined,
                  label: 'নোট',
                  labelWidth: 120,
                  last: true,
                  child: KInput(controller: _notes, multiline: true),
                ),
              ]),
            ),
          ],
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: batch == null
          ? null
          : FootBar(children: [
              KButton(
                label: 'সেভ করুন',
                icon: Icons.save_outlined,
                onPressed: _saving || _loading ? null : () => _save(batch, bagKg),
              ),
            ]),
    );
  }

  Widget _cardTitle({required Widget icon, required String title, Widget? trailing}) => Row(children: [
        icon,
        const SizedBox(width: 10),
        Expanded(child: Text(title, style: AppFonts.heading(size: 24))),
        if (trailing != null) trailing,
      ]);

  Widget _deathCard(int? alive) {
    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardTitle(
          icon: const Circ(icon: Icons.sentiment_very_dissatisfied_outlined, tone: Tone.red, size: 44),
          title: 'মৃত্যু',
          trailing: alive == null ? null : Text('জীবিত ${bnNum(alive)}', style: AppFonts.muted(size: 14)),
        ),
        const SizedBox(height: 12),
        Row(children: [
          _StepButton(icon: Icons.remove, light: true, onTap: () => _setDeaths(_deaths - 1)),
          const SizedBox(width: 8),
          Expanded(
            child: KInput(
              controller: _deathsCtrl,
              number: true,
              decimal: false,
              big: true,
              textAlign: TextAlign.center,
              suffix: 'টি',
              onChanged: (v) => setState(() {
                _deaths = parseBnInt(v) ?? 0;
                if (_deaths == 0) _reason = null;
              }),
            ),
          ),
          const SizedBox(width: 8),
          _StepButton(icon: Icons.add, onTap: () => _setDeaths(_deaths + 1)),
        ]),
        if (_deaths > 0) ...[
          const SizedBox(height: 12),
          Text('মৃত্যুর কারণ', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.textLabel)),
          const SizedBox(height: 8),
          PillGroup<String>(
            options: deathReasons,
            labelOf: (r) => r,
            isSelected: (r) => r == _reason,
            onTap: (r) => setState(() => _reason = r),
          ),
        ],
        const SizedBox(height: 12),
        const RowDivider(),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                const TextSpan(text: 'বাতিল / কালিং '),
                TextSpan(text: '(ঐচ্ছিক)', style: AppFonts.muted(size: 13)),
              ]),
              style: AppFonts.body(weight: FontWeight.w700),
            ),
          ),
          SizedBox(
            width: 110,
            child: KInput(controller: _culls, number: true, decimal: false, hint: '০', textAlign: TextAlign.center),
          ),
        ]),
      ]),
    );
  }

  Widget _feedCard(double bagKg) {
    final kg = _feedKg(bagKg);
    final helper = [
      if (kg > 0)
        _feedInBags ? '= ${bnNum(kg, decimals: 0)} কেজি' : '= ${bnNum(kg / bagKg, decimals: 1)} বস্তা (${bnNum(bagKg)} কেজি/বস্তা)',
      if (_yesterdayFeedKg != null && _yesterdayFeedKg! > 0) 'গতকাল ${bnNum(_yesterdayFeedKg)} কেজি',
    ].join(' · ');

    return KCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardTitle(icon: const Circ(asset: 'assets/svg/sack.svg', size: 44), title: 'খাবার'),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: KInput(controller: _feed, number: true, big: true, onChanged: (_) => setState(() {})),
          ),
          const SizedBox(width: 10),
          SizedBox(
            width: 150,
            child: Segmented<bool>(
              options: const [false, true],
              labelOf: (b) => b ? 'বস্তা' : 'কেজি',
              selected: _feedInBags,
              square: true,
              onChanged: (v) => setState(() => _feedInBags = v),
            ),
          ),
        ]),
        if (helper.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(helper, style: AppFonts.muted(size: 13)),
        ],
        const SizedBox(height: 10),
        PillGroup<String>(
          options: feedTypes,
          labelOf: (t) => t,
          isSelected: (t) => t == _feedType,
          onTap: (t) => setState(() => _feedType = _feedType == t ? null : t),
        ),
      ]),
    );
  }

  Widget _eggCard(int alive) {
    final eggs = parseBnInt(_eggs.text) ?? 0;
    final pct = alive > 0 && eggs > 0 ? eggs * 100 / alive : null;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.yellowSoft,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.yellowBorder, width: 1.5),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _cardTitle(
          icon: const Svg('assets/svg/eggs.svg', size: 44),
          title: 'ডিম',
          trailing: pct == null ? null : Tag('উৎপাদন ${bnPercent(pct)}', tone: Tone.dark),
        ),
        const SizedBox(height: 12),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: Field(
              label: 'ডিম সংগ্রহ (পিস)',
              child: KInput(
                  controller: _eggs, number: true, decimal: false, big: true, onChanged: (_) => setState(() {})),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Field(
              label: 'ভাঙা / নষ্ট (পিস)',
              child: KInput(
                  controller: _broken, number: true, decimal: false, big: true, textColor: AppColors.redDark),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({required this.icon, required this.onTap, this.light = false});
  final IconData icon;
  final VoidCallback onTap;
  final bool light;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(14);
    return Material(
      color: light ? const Color(0xFFE6F2DA) : AppColors.green,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: SizedBox(
          width: 54,
          height: 64,
          child: Icon(icon, size: 30, color: light ? AppColors.green : Colors.white),
        ),
      ),
    );
  }
}
