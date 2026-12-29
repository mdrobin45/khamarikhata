/// Fixed lists used across the app: bird types, business modes, categories.
library;

import 'package:flutter/material.dart';

const _svg = 'assets/svg';

enum BirdType {
  layer('layer', 'লেয়ার মুরগি', 'লেয়ার', '$_svg/hen-layer.svg',
      meat: false, eggs: true, fcr: false, incubationDays: 21),
  broiler('broiler', 'ব্রয়লার', 'ব্রয়লার', '$_svg/hen-broiler.svg',
      meat: true, eggs: false, fcr: true, incubationDays: 21),
  sonali('sonali', 'সোনালি', 'সোনালি', '$_svg/hen-sonali.svg',
      meat: true, eggs: false, fcr: true, incubationDays: 21),
  deshi('deshi', 'দেশি মুরগি', 'দেশি', '$_svg/hen-deshi.svg',
      meat: true, eggs: true, fcr: false, incubationDays: 21),
  duck('duck', 'হাঁস', 'হাঁস', '$_svg/duck.svg',
      meat: true, eggs: true, fcr: false, incubationDays: 28),
  quail('quail', 'কোয়েল', 'কোয়েল', '$_svg/quail.svg',
      meat: true, eggs: true, fcr: false, incubationDays: 18),
  turkey('turkey', 'টার্কি', 'টার্কি', '$_svg/turkey.svg',
      meat: true, eggs: false, fcr: false, incubationDays: 28);

  const BirdType(this.code, this.label, this.shortLabel, this.asset,
      {required this.meat,
      required this.eggs,
      required this.fcr,
      required this.incubationDays});

  final String code;
  final String label;
  final String shortLabel;
  final String asset;
  final bool meat;
  final bool eggs;
  final bool fcr;
  final int incubationDays;

  static BirdType fromCode(String code) =>
      BirdType.values.firstWhere((b) => b.code == code, orElse: () => BirdType.broiler);
}

/// Value stored in farms.birdTypes for the hatchery option (not a BirdType).
const hatcheryCode = 'hatchery';
const hatcheryLabel = 'হ্যাচারি / ডিম ফোটানো';
const hatcheryAsset = '$_svg/incubator.svg';

enum BusinessMode {
  own('own', 'নিজের টাকায়', 'নিজের'),
  contract('contract', 'কোম্পানির চুক্তিতে', 'চুক্তি');

  const BusinessMode(this.code, this.label, this.shortLabel);
  final String code;
  final String label;
  final String shortLabel;

  static BusinessMode fromCode(String code) =>
      BusinessMode.values.firstWhere((b) => b.code == code, orElse: () => BusinessMode.own);
}

/// Farm-level setting chosen in onboarding.
enum FarmBusiness {
  own('own', 'নিজের টাকায়', 'খরচ ও আয় আমার নিজের'),
  contract('contract', 'কোম্পানির চুক্তিতে', 'কোম্পানি খাবার ও ঔষধ দেয়'),
  both('both', 'দুটোই', 'প্রতিটি ব্যাচে বেছে নেব');

  const FarmBusiness(this.code, this.label, this.subtitle);
  final String code;
  final String label;
  final String subtitle;

  static FarmBusiness fromCode(String code) =>
      FarmBusiness.values.firstWhere((b) => b.code == code, orElse: () => FarmBusiness.own);
}

enum BatchStatus {
  active('active', 'চলমান'),
  closed('closed', 'বন্ধ');

  const BatchStatus(this.code, this.label);
  final String code;
  final String label;

  static BatchStatus fromCode(String code) =>
      BatchStatus.values.firstWhere((b) => b.code == code, orElse: () => BatchStatus.active);
}

const deathReasons = ['রোগ', 'গরম', 'ঠান্ডা', 'চাপা পড়া', 'শিকারি প্রাণী', 'অজানা', 'অন্যান্য'];

const feedTypes = ['স্টার্টার', 'গ্রোয়ার', 'ফিনিশার', 'লেয়ার'];

enum PaymentMethod {
  cash('cash', 'নগদ'),
  bkash('bkash', 'বিকাশ'),
  nagad('nagad', 'নগদ অ্যাপ'),
  bank('bank', 'ব্যাংক'),
  due('due', 'বাকি');

  const PaymentMethod(this.code, this.label);
  final String code;
  final String label;

  static PaymentMethod fromCode(String code) =>
      PaymentMethod.values.firstWhere((p) => p.code == code, orElse: () => PaymentMethod.cash);
}

enum ExpenseCategory {
  chicks('chicks', 'বাচ্চা কেনা', Icons.egg_alt_outlined),
  feed('feed', 'খাবার', Icons.shopping_bag_outlined),
  medicine('medicine', 'ঔষধ', Icons.medication_outlined),
  vaccine('vaccine', 'ভ্যাকসিন', Icons.vaccines_outlined),
  labour('labour', 'লেবার / বেতন', Icons.person_outline),
  electricity('electricity', 'বিদ্যুৎ', Icons.bolt_outlined),
  litter('litter', 'তুষ / লিটার', Icons.eco_outlined),
  transport('transport', 'পরিবহন', Icons.local_shipping_outlined),
  fuel('fuel', 'জ্বালানি', Icons.local_fire_department_outlined),
  packaging('packaging', 'ট্রে / প্যাকেট', Icons.inventory_2_outlined),
  equipment('equipment', 'যন্ত্রপাতি', Icons.handyman_outlined),
  repair('repair', 'মেরামত', Icons.build_outlined),
  eggPurchase('egg_purchase', 'ডিম কেনা', Icons.egg_outlined),
  other('other', 'অন্যান্য', Icons.more_horiz);

  const ExpenseCategory(this.code, this.label, this.icon);
  final String code;
  final String label;
  final IconData icon;

  /// Categories shown in the "add expense" grid (chick cost is added
  /// automatically when a batch is opened).
  static List<ExpenseCategory> get pickable =>
      values.where((c) => c != ExpenseCategory.chicks).toList();

  static ExpenseCategory fromCode(String code) =>
      ExpenseCategory.values.firstWhere((c) => c.code == code, orElse: () => ExpenseCategory.other);
}

enum IncomeCategory {
  birds('birds', 'মুরগি / পাখি', Icons.flutter_dash),
  eggs('eggs', 'ডিম', Icons.egg_outlined),
  chicks('chicks', 'বাচ্চা', Icons.egg_alt_outlined),
  spentHens('spent_hens', 'বাতিল মুরগি', Icons.sell_outlined),
  manure('manure', 'বিষ্ঠা / জৈব সার', Icons.compost_outlined),
  sacks('sacks', 'খালি বস্তা', Icons.shopping_bag_outlined),
  companyPayment('company_payment', 'কোম্পানির পেমেন্ট', Icons.handshake_outlined),
  companyPickup('company_pickup', 'কোম্পানি মুরগি নিয়েছে', Icons.local_shipping_outlined),
  other('other', 'অন্যান্য', Icons.more_horiz);

  const IncomeCategory(this.code, this.label, this.icon);
  final String code;
  final String label;
  final IconData icon;

  /// Birds leave the flock with these categories.
  bool get removesBirds =>
      this == IncomeCategory.birds ||
      this == IncomeCategory.spentHens ||
      this == IncomeCategory.companyPickup;

  static IncomeCategory fromCode(String code) =>
      IncomeCategory.values.firstWhere((c) => c.code == code, orElse: () => IncomeCategory.other);
}

/// Units for selling eggs. Everything is stored as pieces.
enum EggUnit {
  piece('piece', 'পিস', 1),
  hali('hali', 'হালি (৪)', 4),
  tray('tray', 'ট্রে (৩০)', 30);

  const EggUnit(this.code, this.label, this.pieces);
  final String code;
  final String label;
  final int pieces;
}

/// Default bag weight in kg, changeable in settings later.
const defaultBagKg = 50.0;
