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
import '../../widgets/ui.dart';

// ---------------------------------------------------------------------------
// Draft kept in memory while the user moves through the steps
// ---------------------------------------------------------------------------

class OnboardingDraft {
  const OnboardingDraft({
    this.farmId,
    this.name = '',
    this.owner = '',
    this.address = '',
    this.phone = '',
    this.birdTypes = const {},
    this.business,
  });

  final String? farmId;
  final String name;
  final String owner;
  final String address;
  final String phone;
  final Set<String> birdTypes;
  final FarmBusiness? business;

  OnboardingDraft copyWith({
    String? farmId,
    String? name,
    String? owner,
    String? address,
    String? phone,
    Set<String>? birdTypes,
    FarmBusiness? business,
  }) =>
      OnboardingDraft(
        farmId: farmId ?? this.farmId,
        name: name ?? this.name,
        owner: owner ?? this.owner,
        address: address ?? this.address,
        phone: phone ?? this.phone,
        birdTypes: birdTypes ?? this.birdTypes,
        business: business ?? this.business,
      );
}

class OnboardingDraftNotifier extends Notifier<OnboardingDraft> {
  @override
  OnboardingDraft build() => const OnboardingDraft();

  void set(OnboardingDraft d) => state = d;

  /// Pre-fills from an existing farm (e.g. editing from settings).
  void loadFrom(Farm f) => state = OnboardingDraft(
        farmId: f.id,
        name: f.name,
        owner: f.ownerName ?? '',
        address: f.address ?? '',
        phone: f.phone ?? '',
        birdTypes: f.birdTypes,
        business: f.business,
      );

  void toggleBird(String code) {
    final s = {...state.birdTypes};
    if (!s.remove(code)) s.add(code);
    state = state.copyWith(birdTypes: s);
  }
}

final onboardingDraftProvider =
    NotifierProvider<OnboardingDraftNotifier, OnboardingDraft>(OnboardingDraftNotifier.new);

// ---------------------------------------------------------------------------
// Shared layout: back button, logo, "ধাপ x / ৪", title
// ---------------------------------------------------------------------------

class _OnboardingScaffold extends StatelessWidget {
  const _OnboardingScaffold({
    required this.step,
    required this.title,
    required this.subtitle,
    required this.child,
    required this.footer,
    this.onBack,
  });

  final int step;
  final String title;
  final String subtitle;
  final Widget child;
  final Widget footer;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 16, 0),
              child: Row(children: [
                IconButton(
                  icon: const Icon(Icons.arrow_back, color: AppColors.green, size: 28),
                  onPressed: onBack,
                ),
                const Expanded(child: Center(child: AppLogo(size: 26))),
                const SizedBox(width: 48),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Row(children: [
                Text('ধাপ ${bnDigits(step)} / ৪',
                    style: AppFonts.body(size: 15, weight: FontWeight.w700, color: AppColors.textLabel)),
                const SizedBox(width: 12),
                Expanded(child: StepsBar(current: step, total: 4)),
              ]),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
                children: [
                  Text(title,
                      textAlign: TextAlign.center,
                      style: AppFonts.heading(size: 30, weight: FontWeight.w800, height: 1.15)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      textAlign: TextAlign.center,
                      style: AppFonts.body(size: 16, weight: FontWeight.w500, color: AppColors.textSub)),
                  const SizedBox(height: 18),
                  child,
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 12), child: footer),
            ),
          ],
        ),
      ),
    );
  }
}

class _FooterNote extends StatelessWidget {
  const _FooterNote();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text('পরে সেটিংস থেকে পরিবর্তন করা যাবে',
            textAlign: TextAlign.center, style: AppFonts.muted(size: 14)),
      );
}

// ---------------------------------------------------------------------------
// Step 2: farm info (design: FarmInfo.html)
// ---------------------------------------------------------------------------

class FarmInfoScreen extends ConsumerStatefulWidget {
  const FarmInfoScreen({super.key});

  @override
  ConsumerState<FarmInfoScreen> createState() => _FarmInfoScreenState();
}

class _FarmInfoScreenState extends ConsumerState<FarmInfoScreen> {
  final _name = TextEditingController();
  final _owner = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();

  @override
  void initState() {
    super.initState();
    final d = ref.read(onboardingDraftProvider);
    _name.text = d.name;
    _owner.text = d.owner;
    _address.text = d.address;
    _phone.text = d.phone;
    // If a farm already exists (came from the cloud), start from it.
    if (d.farmId == null) {
      ref.read(farmRepoProvider).current().then((f) {
        if (f == null || !mounted) return;
        ref.read(onboardingDraftProvider.notifier).loadFrom(f);
        setState(() {
          _name.text = f.name;
          _owner.text = f.ownerName ?? '';
          _address.text = f.address ?? '';
          _phone.text = f.phone ?? '';
        });
      });
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _owner.dispose();
    _address.dispose();
    _phone.dispose();
    super.dispose();
  }

  void _next() {
    if (_name.text.trim().isEmpty) {
      showToast(context, 'খামারের নাম লিখুন');
      return;
    }
    final n = ref.read(onboardingDraftProvider.notifier);
    n.set(ref.read(onboardingDraftProvider).copyWith(
          name: _name.text.trim(),
          owner: _owner.text.trim(),
          address: _address.text.trim(),
          phone: _phone.text.trim(),
        ));
    context.push(Routes.birdTypes);
  }

  Future<void> _back() async {
    // Going back to the welcome screen undoes the login choice.
    final session = ref.read(sessionProvider);
    if (session.mode == LoginMode.guest) await session.setMode(LoginMode.none);
    if (mounted) context.go(Routes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    return _OnboardingScaffold(
      step: 2,
      title: 'আপনার খামারের তথ্য দিন',
      subtitle: 'খামারের পরিচিতি দিয়ে শুরু করি',
      onBack: _back,
      footer: KButton(label: 'পরবর্তী ধাপ', trailingIcon: Icons.arrow_forward, onPressed: _next),
      child: Column(children: [
        Field(
          label: 'খামারের নাম',
          required: true,
          child: KInput(controller: _name, icon: Icons.home_work_outlined, hint: 'যেমন: সবুজ পোল্ট্রি ফার্ম'),
        ),
        const SizedBox(height: 14),
        Field(
          label: 'মালিকের নাম',
          child: KInput(controller: _owner, icon: Icons.person_outline),
        ),
        const SizedBox(height: 14),
        Field(
          label: 'ঠিকানা (ঐচ্ছিক)',
          child: KInput(controller: _address, icon: Icons.location_on_outlined),
        ),
        const SizedBox(height: 14),
        Field(
          label: 'মোবাইল নম্বর (ঐচ্ছিক)',
          child: KInput(
            controller: _phone,
            icon: Icons.phone_outlined,
            number: true,
            decimal: false,
            keyboardType: TextInputType.phone,
          ),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 3: what do you raise? (design: BirdTypes.html)
// ---------------------------------------------------------------------------

class BirdTypesScreen extends ConsumerWidget {
  const BirdTypesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(onboardingDraftProvider);
    final notifier = ref.read(onboardingDraftProvider.notifier);

    final options = <(String code, String label, String asset)>[
      for (final b in BirdType.values) (b.code, b.label, b.asset),
      (hatcheryCode, hatcheryLabel, hatcheryAsset),
    ];

    return _OnboardingScaffold(
      step: 3,
      title: 'কী পালন করেন?',
      subtitle: 'একাধিক ধরন বেছে নিতে পারবেন',
      onBack: () => context.pop(),
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        KButton(
          label: 'পরবর্তী ধাপ',
          trailingIcon: Icons.arrow_forward,
          onPressed: draft.birdTypes.isEmpty
              ? null
              : () {
                  if (draft.birdTypes.length == 1 && draft.birdTypes.contains(hatcheryCode)) {
                    showToast(context, 'কমপক্ষে একটি পাখির ধরনও বেছে নিন');
                    return;
                  }
                  context.push(Routes.business);
                },
        ),
        const _FooterNote(),
      ]),
      child: GridView.count(
        crossAxisCount: 2,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: 1.6,
        children: [
          for (final (code, label, asset) in options)
            _BirdOption(
              label: label,
              asset: asset,
              selected: draft.birdTypes.contains(code),
              onTap: () => notifier.toggleBird(code),
            ),
        ],
      ),
    );
  }
}

class _BirdOption extends StatelessWidget {
  const _BirdOption({required this.label, required this.asset, required this.selected, required this.onTap});
  final String label;
  final String asset;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return KCard(
      style: selected ? CardStyle.selected : CardStyle.normal,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      onTap: onTap,
      child: Row(children: [
        Svg(asset, size: 58),
        const SizedBox(width: 6),
        Expanded(
          child: Text(label,
              maxLines: 3,
              style: AppFonts.heading(size: 18, color: AppColors.text, height: 1.15)),
        ),
        CheckBox30(checked: selected),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Step 4: business type (design: BusinessType.html)
// ---------------------------------------------------------------------------

class BusinessTypeScreen extends ConsumerStatefulWidget {
  const BusinessTypeScreen({super.key});

  @override
  ConsumerState<BusinessTypeScreen> createState() => _BusinessTypeScreenState();
}

class _BusinessTypeScreenState extends ConsumerState<BusinessTypeScreen> {
  bool _saving = false;

  Future<void> _finish() async {
    final draft = ref.read(onboardingDraftProvider);
    if (draft.business == null) return;
    setState(() => _saving = true);
    final farm = Farm(
      id: draft.farmId ?? newId(),
      name: draft.name,
      ownerName: draft.owner,
      address: draft.address,
      phone: draft.phone,
      birdTypes: draft.birdTypes,
      business: draft.business!,
    );
    await ref.read(farmRepoProvider).save(farm);
    if (!mounted) return;
    context.go(Routes.onboardDone);
    await ref.read(sessionProvider).setOnboarded(true);
  }

  @override
  Widget build(BuildContext context) {
    final draft = ref.watch(onboardingDraftProvider);
    final notifier = ref.read(onboardingDraftProvider.notifier);
    const assets = {
      FarmBusiness.own: 'assets/svg/wallet.svg',
      FarmBusiness.contract: 'assets/svg/handshake.svg',
      FarmBusiness.both: 'assets/svg/coins-g.svg',
    };

    return _OnboardingScaffold(
      step: 4,
      title: 'ব্যবসার ধরন বেছে নিন',
      subtitle: 'আপনার খামারের হিসাব সেই অনুযায়ী সাজানো হবে',
      onBack: () => context.pop(),
      footer: Column(mainAxisSize: MainAxisSize.min, children: [
        KButton(
          label: 'শেষ করুন',
          icon: Icons.check,
          onPressed: draft.business == null || _saving ? null : _finish,
        ),
        const _FooterNote(),
      ]),
      child: Column(children: [
        for (final b in FarmBusiness.values) ...[
          KCard(
            style: draft.business == b ? CardStyle.selected : CardStyle.normal,
            onTap: () => notifier.set(draft.copyWith(business: b)),
            child: Row(children: [
              PicTile(assets[b]!, size: 72),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.label, style: AppFonts.heading(size: 22, color: AppColors.text)),
                  Text(b.subtitle, style: AppFonts.muted(size: 15)),
                ]),
              ),
              Radio28(checked: draft.business == b),
            ]),
          ),
          const SizedBox(height: 12),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Done (design: OnboardDone.html)
// ---------------------------------------------------------------------------

class OnboardDoneScreen extends ConsumerWidget {
  const OnboardDoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final farm = ref.watch(farmProvider).valueOrNull;
    final mode = ref.watch(sessionProvider).mode;

    String raises() {
      if (farm == null) return '—';
      final names = [
        for (final b in BirdType.values)
          if (farm.birdTypes.contains(b.code)) b.label,
        if (farm.hasHatchery) 'হ্যাচারি',
      ];
      return names.join(', ');
    }

    String business() => switch (farm?.business) {
          FarmBusiness.own => 'নিজের টাকায়',
          FarmBusiness.contract => 'কোম্পানির চুক্তিতে',
          FarmBusiness.both => 'নিজের ও চুক্তি দুটোই',
          null => '—',
        };

    Widget row(String label, Widget value) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 110, child: Text(label, style: AppFonts.muted(size: 15))),
            Expanded(child: value),
          ]),
        );

    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const SizedBox(height: 16),
          const AppLogo(size: 26),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                const Center(child: Circ(icon: Icons.check, size: 96)),
                const SizedBox(height: 16),
                Text('সব প্রস্তুত!',
                    textAlign: TextAlign.center,
                    style: AppFonts.heading(size: 32, weight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text('এখন প্রথম ব্যাচ যোগ করুন। সব হিসাব ব্যাচ ধরে হবে।',
                    textAlign: TextAlign.center,
                    style: AppFonts.body(size: 16, color: AppColors.textSub)),
                const SizedBox(height: 20),
                KCard(
                  child: Column(children: [
                    row('খামার', Text(farm?.name ?? '—', style: AppFonts.body(weight: FontWeight.w700))),
                    const RowDivider(),
                    row('পালন করেন', Text(raises(), style: AppFonts.body(weight: FontWeight.w600))),
                    const RowDivider(),
                    row('ব্যবসার ধরন', Text(business(), style: AppFonts.body(weight: FontWeight.w600))),
                    const RowDivider(),
                    row(
                      'ডাটা',
                      Row(children: [
                        Icon(
                            mode == LoginMode.google
                                ? Icons.cloud_done_outlined
                                : Icons.phone_android,
                            size: 20,
                            color: AppColors.greenMid),
                        const SizedBox(width: 6),
                        Text(mode == LoginMode.google ? 'ক্লাউডে ব্যাকআপ' : 'শুধু এই ফোনে',
                            style: AppFonts.body(weight: FontWeight.w600)),
                      ]),
                    ),
                  ]),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(children: [
              KButton(
                label: 'প্রথম ব্যাচ যোগ করুন',
                icon: Icons.add,
                onPressed: () {
                  final router = GoRouter.of(context);
                  router.go(Routes.home);
                  router.push(Routes.newBatch);
                },
              ),
              const SizedBox(height: 10),
              KButton(
                label: 'পরে করব, হোমে যাই',
                style: BtnStyle.outline,
                onPressed: () => context.go(Routes.home),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}
