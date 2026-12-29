import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../core/domain.dart';
import '../../data/models/models.dart';
import '../../state/providers.dart';
import '../../widgets/ui.dart';

/// Edit screens for the farm, opened from "আরও". They change only the
/// farm record; existing batches keep their own bird type and business mode.

Farm _copy(Farm f, {String? name, String? owner, String? address, String? phone, Set<String>? birds, FarmBusiness? business}) =>
    Farm(
      id: f.id,
      name: name ?? f.name,
      ownerName: owner ?? f.ownerName,
      address: address ?? f.address,
      phone: phone ?? f.phone,
      birdTypes: birds ?? f.birdTypes,
      business: business ?? f.business,
    );

class _EditScaffold extends StatelessWidget {
  const _EditScaffold({required this.title, required this.child, required this.onSave, this.saving = false});
  final String title;
  final Widget child;
  final VoidCallback? onSave;
  final bool saving;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: GreenBar(title: title),
        body: ListView(padding: const EdgeInsets.all(16), children: [child]),
        bottomNavigationBar: FootBar(children: [
          Expanded(child: KButton(label: 'সেভ করুন', icon: Icons.check, onPressed: saving ? null : onSave)),
        ]),
      );
}

// ---------------------------------------------------------------------------

class FarmInfoEditScreen extends ConsumerStatefulWidget {
  const FarmInfoEditScreen({super.key});

  @override
  ConsumerState<FarmInfoEditScreen> createState() => _FarmInfoEditScreenState();
}

class _FarmInfoEditScreenState extends ConsumerState<FarmInfoEditScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  Farm? _farm;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    ref.read(farmRepoProvider).current().then((f) {
      if (f == null || !mounted) return;
      setState(() {
        _farm = f;
        _name.text = f.name;
        _owner.text = f.ownerName ?? '';
        _address.text = f.address ?? '';
        _phone.text = f.phone ?? '';
      });
    });
  }

  @override
  void dispose() {
    for (final c in [_name, _owner, _address, _phone]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final f = _farm;
    if (f == null) return;
    if (_name.text.trim().isEmpty) return showToast(context, 'খামারের নাম লিখুন');
    setState(() => _saving = true);
    await ref.read(farmRepoProvider).save(_copy(f,
        name: _name.text.trim(), owner: _owner.text.trim(), address: _address.text.trim(), phone: _phone.text.trim()));
    if (!mounted) return;
    showToast(context, 'খামারের তথ্য সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return _EditScaffold(
      title: 'খামারের তথ্য',
      saving: _saving || _farm == null,
      onSave: _save,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Field(label: 'খামারের নাম', required: true, child: KInput(controller: _name, icon: Icons.home_work_outlined)),
        const SizedBox(height: 14),
        Field(label: 'মালিকের নাম', child: KInput(controller: _owner, icon: Icons.person_outline)),
        const SizedBox(height: 14),
        Field(label: 'ঠিকানা', child: KInput(controller: _address, icon: Icons.location_on_outlined)),
        const SizedBox(height: 14),
        Field(
          label: 'মোবাইল নম্বর',
          child: KInput(controller: _phone, icon: Icons.phone_outlined, keyboardType: TextInputType.phone),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------

class BirdTypesEditScreen extends ConsumerStatefulWidget {
  const BirdTypesEditScreen({super.key});

  @override
  ConsumerState<BirdTypesEditScreen> createState() => _BirdTypesEditScreenState();
}

class _BirdTypesEditScreenState extends ConsumerState<BirdTypesEditScreen> {
  Set<String>? _birds;
  bool _saving = false;

  Future<void> _save(Farm f) async {
    final birds = _birds ?? f.birdTypes;
    if (birds.where((c) => c != hatcheryCode).isEmpty) {
      return showToast(context, 'কমপক্ষে একটি পাখির ধরন বেছে নিন');
    }
    setState(() => _saving = true);
    await ref.read(farmRepoProvider).save(_copy(f, birds: birds));
    if (!mounted) return;
    showToast(context, 'সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmProvider).valueOrNull;
    final birds = _birds ?? farm?.birdTypes ?? const <String>{};
    final options = <(String, String, String)>[
      for (final b in BirdType.values) (b.code, b.label, b.asset),
      (hatcheryCode, hatcheryLabel, hatcheryAsset),
    ];

    return _EditScaffold(
      title: 'কী পালন করেন',
      saving: _saving || farm == null,
      onSave: farm == null ? null : () => _save(farm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('এখানে বাছাই করা ধরনগুলো নতুন ব্যাচ খোলার সময় দেখাবে। আগের ব্যাচ বদলাবে না।',
            style: AppFonts.muted(size: 14)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 1.6,
          children: [
            for (final (code, label, asset) in options)
              KCard(
                style: birds.contains(code) ? CardStyle.selected : CardStyle.normal,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                onTap: () => setState(() {
                  final next = {...birds};
                  if (!next.remove(code)) next.add(code);
                  _birds = next;
                }),
                child: Row(children: [
                  Svg(asset, size: 54),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(label,
                        maxLines: 3, style: AppFonts.heading(size: 17, color: AppColors.text, height: 1.15)),
                  ),
                  CheckBox30(checked: birds.contains(code)),
                ]),
              ),
          ],
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------

class BusinessEditScreen extends ConsumerStatefulWidget {
  const BusinessEditScreen({super.key});

  @override
  ConsumerState<BusinessEditScreen> createState() => _BusinessEditScreenState();
}

class _BusinessEditScreenState extends ConsumerState<BusinessEditScreen> {
  FarmBusiness? _business;
  bool _saving = false;

  static const _assets = {
    FarmBusiness.own: 'assets/svg/wallet.svg',
    FarmBusiness.contract: 'assets/svg/handshake.svg',
    FarmBusiness.both: 'assets/svg/coins-g.svg',
  };

  Future<void> _save(Farm f) async {
    setState(() => _saving = true);
    await ref.read(farmRepoProvider).save(_copy(f, business: _business ?? f.business));
    if (!mounted) return;
    showToast(context, 'সেভ হয়েছে');
    context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final farm = ref.watch(farmProvider).valueOrNull;
    final selected = _business ?? farm?.business;

    return _EditScaffold(
      title: 'ব্যবসার ধরন',
      saving: _saving || farm == null,
      onSave: farm == null ? null : () => _save(farm),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('নতুন ব্যাচে কোনটি আগে থেকে বাছাই থাকবে, তা ঠিক করে। চলমান ব্যাচের হিসাব বদলাবে না।',
            style: AppFonts.muted(size: 14)),
        const SizedBox(height: 12),
        for (final b in FarmBusiness.values) ...[
          KCard(
            style: selected == b ? CardStyle.selected : CardStyle.normal,
            onTap: () => setState(() => _business = b),
            child: Row(children: [
              PicTile(_assets[b]!, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.label, style: AppFonts.heading(size: 21, color: AppColors.text)),
                  Text(b.subtitle, style: AppFonts.muted(size: 14)),
                ]),
              ),
              Radio28(checked: selected == b),
            ]),
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}
