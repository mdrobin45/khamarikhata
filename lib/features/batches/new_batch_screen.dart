import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../core/bn.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../data/repositories/repositories.dart';
import '../../state/providers.dart';
import '../../widgets/batch_picker.dart';
import '../../widgets/ui.dart';

/// Open a new batch (design: NewBatch.html).
class NewBatchScreen extends ConsumerStatefulWidget {
  const NewBatchScreen({super.key, this.initialType, this.fromHatchId});
  final BirdType? initialType;

  /// Start the batch with chicks from this finished hatch.
  final String? fromHatchId;

  @override
  ConsumerState<NewBatchScreen> createState() => _NewBatchScreenState();
}

class _NewBatchScreenState extends ConsumerState<NewBatchScreen> {
  final _name = TextEditingController();
  final _breed = TextEditingController();
  final _company = TextEditingController();
  final _startAge = TextEditingController(text: '1');
  final _count = TextEditingController();
  final _bonus = TextEditingController();
  final _price = TextEditingController();
  final _supplier = TextEditingController();
  final _shed = TextEditingController();
  final _notes = TextEditingController();

  BirdType? _type;
  BusinessMode _mode = BusinessMode.own;
  DateTime _start = dateOnly(DateTime.now());
  bool _nameTouched = false;
  bool _saving = false;
  bool _initialised = false;
  String? _hatchId;
  String? _hatchName;

  /// Fills the form from a finished hatch: its remaining chicks, valued at
  /// the hatch's cost per chick.
  Future<void> _prefillFromHatch(String id) async {
    final s = await ref.read(hatchStatsProvider(id).future);
    if (s == null || !mounted) return;
    final h = s.hatch;
    setState(() {
      _hatchId = h.id;
      _hatchName = h.name;
      _mode = BusinessMode.own;
      _start = h.hatchDate ?? _start;
      _startAge.text = '1';
      _count.text = '${s.remaining}';
      final c = s.costPerChick ?? 0;
      _price.text = c == 0 ? '0' : c.toStringAsFixed(2);
      _supplier.text = 'নিজের হ্যাচারি · ${h.name}';
    });
    await _setType(h.species.birdType);
  }

  @override
  void dispose() {
    for (final c in [_name, _breed, _company, _startAge, _count, _bonus, _price, _supplier, _shed, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _setType(BirdType t) async {
    setState(() => _type = t);
    if (!_nameTouched) {
      final name = await ref.read(suggestedBatchNameProvider(t).future);
      if (mounted && !_nameTouched) _name.text = name;
    }
  }

  double get _chickCost {
    final n = parseBnInt(_count.text) ?? 0;
    final p = parseBnNum(_price.text) ?? 0;
    return n * p;
  }

  Future<void> _save() async {
    final type = _type;
    final count = parseBnInt(_count.text) ?? 0;
    final price = parseBnNum(_price.text);
    if (type == null) return showToast(context, 'পাখির ধরন বাছাই করুন');
    if (_name.text.trim().isEmpty) return showToast(context, 'ব্যাচের নাম লিখুন');
    if (count <= 0) return showToast(context, 'বাচ্চার সংখ্যা লিখুন');
    if (_mode == BusinessMode.contract && _company.text.trim().isEmpty) {
      return showToast(context, 'কোম্পানির নাম লিখুন');
    }
    if (_mode == BusinessMode.own && _hatchId == null && (price == null || price <= 0)) {
      return showToast(context, 'বাচ্চার দাম লিখুন');
    }

    setState(() => _saving = true);
    final farm = await ref.read(farmRepoProvider).current();
    final batch = Batch(
      id: newId(),
      farmId: farm?.id,
      name: _name.text,
      birdType: type,
      breed: _breed.text,
      businessMode: _mode,
      companyName: _mode == BusinessMode.contract ? _company.text : null,
      startDate: _start,
      startAgeDays: parseBnInt(_startAge.text) ?? 1,
      initialCount: count,
      bonusCount: parseBnInt(_bonus.text) ?? 0,
      chickPrice: price,
      supplier: _supplier.text,
      shed: _shed.text,
      notes: _notes.text,
      sourceHatchBatchId: _hatchId,
    );
    await ref.read(batchRepoProvider).create(batch);
    // The batch now has a vaccine schedule, so reminders become useful.
    await ref.read(reminderServiceProvider).requestPermission();
    if (!mounted) return;
    showToast(context, '${batch.name} খোলা হয়েছে');
    context.pushReplacement(Routes.batch(batch.id));
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmProvider).valueOrNull;
    final birds = (farm?.birds.isNotEmpty ?? false) ? farm!.birds : BirdType.values;

    if (!_initialised && farm != null) {
      _initialised = true;
      if (farm.business == FarmBusiness.contract) _mode = BusinessMode.contract;
      final hatchId = widget.fromHatchId;
      if (hatchId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _prefillFromHatch(hatchId));
      } else {
        final t = widget.initialType ?? (birds.length == 1 ? birds.first : null);
        if (t != null) WidgetsBinding.instance.addPostFrameCallback((_) => _setType(t));
      }
    }
    final askMode = farm == null || farm.business == FarmBusiness.both;

    return Scaffold(
      appBar: const GreenBar(title: 'নতুন ব্যাচ'),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_hatchName != null) ...[
            KCard(
              style: CardStyle.tinted,
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const Svg('assets/svg/chick.svg', size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('$_hatchName-এর বাচ্চা দিয়ে নতুন ব্যাচ। বাচ্চার দাম হ্যাচের খরচ থেকে ধরা হয়েছে।',
                      style: AppFonts.body(size: 14)),
                ),
              ]),
            ),
            const SizedBox(height: 12),
          ],
          const SectionHeader('সাধারণ তথ্য', icon: Icons.info_outline),
          const SizedBox(height: 12),
          Text('পাখির ধরন *', style: AppFonts.body(weight: FontWeight.w700, color: AppColors.textLabel)),
          const SizedBox(height: 8),
          SizedBox(
            height: 108,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: birds.length,
              separatorBuilder: (_, __) => const SizedBox(width: 10),
              itemBuilder: (_, i) {
                final b = birds[i];
                return SizedBox(
                  width: 96,
                  child: KCard(
                    style: _type == b ? CardStyle.selected : CardStyle.normal,
                    padding: const EdgeInsets.all(6),
                    onTap: () => _setType(b),
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                      Svg(b.asset, size: 52),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(b.shortLabel,
                            maxLines: 1,
                            style: AppFonts.body(size: 14, weight: FontWeight.w600, height: 1.2)),
                      ),
                    ]),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 14),
          Field(
            label: 'ব্যাচের নাম',
            required: true,
            child: KInput(
              controller: _name,
              icon: Icons.label_outline,
              onChanged: (_) => _nameTouched = true,
            ),
          ),
          const SizedBox(height: 14),
          Field(
            label: 'জাত / স্ট্রেইন',
            child: KInput(controller: _breed, icon: Icons.science_outlined, hint: 'যেমন: কব-৫০০'),
          ),
          if (askMode) ...[
            const SizedBox(height: 14),
            Field(
              label: 'ব্যবসার ধরন',
              required: true,
              child: Segmented<BusinessMode>(
                options: BusinessMode.values,
                labelOf: (m) => m == BusinessMode.own ? 'নিজের টাকায়' : 'চুক্তি',
                selected: _mode,
                onChanged: (m) => setState(() => _mode = m),
              ),
            ),
          ],
          if (_mode == BusinessMode.contract) ...[
            const SizedBox(height: 10),
            KCard(
              style: CardStyle.tinted,
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                const Icon(Icons.info_outline, color: AppColors.blueTagText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('চুক্তিতে খাবার ও ঔষধ আপনার খরচে যোগ হবে না',
                      style: AppFonts.body(size: 14)),
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Field(
              label: 'কোম্পানির নাম',
              required: true,
              child: KInput(controller: _company, icon: Icons.handshake_outlined),
            ),
          ],
          const SizedBox(height: 20),
          const SectionHeader('বাচ্চার তথ্য', icon: Icons.egg_alt_outlined),
          const SizedBox(height: 12),
          Field(
            label: 'শুরুর তারিখ',
            required: true,
            child: PickerBox(
              icon: Icons.calendar_today_outlined,
              text: bnDate(_start),
              onTap: () async {
                final d = await pickPastDate(context, _start);
                if (d != null) setState(() => _start = d);
              },
            ),
          ),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Field(
                label: 'শুরুতে বয়স',
                required: true,
                child: KInput(controller: _startAge, number: true, decimal: false, suffix: 'দিন'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Field(
                label: 'বাচ্চার সংখ্যা',
                required: true,
                child: KInput(
                  controller: _count,
                  number: true,
                  decimal: false,
                  suffix: 'টি',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Field(
                label: 'ফ্রি / বোনাস',
                child: KInput(controller: _bonus, number: true, decimal: false, suffix: 'টি'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Field(
                label: 'বাচ্চার দাম',
                required: _mode == BusinessMode.own,
                child: KInput(
                  controller: _price,
                  number: true,
                  prefix: '৳',
                  suffix: '/ টি',
                  onChanged: (_) => setState(() {}),
                ),
              ),
            ),
          ]),
          const SizedBox(height: 14),
          Field(
            label: 'হ্যাচারি / সরবরাহকারী',
            child: KInput(controller: _supplier, icon: Icons.storefront_outlined),
          ),
          if (_chickCost > 0) ...[
            const SizedBox(height: 14),
            KCard(
              style: CardStyle.yellow,
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text('বাচ্চা কেনার খরচ', style: AppFonts.body(weight: FontWeight.w600))),
                  Text(bnTaka(_chickCost), style: AppFonts.number(size: 24, color: AppColors.redDark)),
                ]),
                const SizedBox(height: 4),
                Text('নিজে থেকেই ব্যাচের খরচে যোগ হবে, ভ্যাকসিন সূচিও তৈরি হবে', style: AppFonts.muted(size: 13)),
              ]),
            ),
          ],
          const SizedBox(height: 20),
          const SectionHeader('অন্যান্য', icon: Icons.more_horiz),
          const SizedBox(height: 12),
          Field(label: 'শেড / ঘর', child: KInput(controller: _shed, icon: Icons.warehouse_outlined, hint: 'যেমন: শেড-১')),
          const SizedBox(height: 14),
          Field(label: 'নোট', child: KInput(controller: _notes, multiline: true)),
          const SizedBox(height: 8),
        ],
      ),
      bottomNavigationBar: FootBar(children: [
        KButton(label: 'ব্যাচ খুলুন', icon: Icons.check, onPressed: _saving ? null : _save),
      ]),
    );
  }
}
