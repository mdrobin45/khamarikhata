/// Plain data classes mapped to the SQLite tables in app_database.dart.
library;

import '../../core/bn.dart';
import '../../core/domain.dart';

double? _d(Object? v) => v == null ? null : (v as num).toDouble();
int _i(Object? v, [int fallback = 0]) => v == null ? fallback : (v as num).toInt();
int? _iN(Object? v) => v == null ? null : (v as num).toInt();
String? _s(Object? v) => v == null ? null : v as String;
String? _blankToNull(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

class Farm {
  Farm({
    required this.id,
    required this.name,
    this.ownerName,
    this.address,
    this.phone,
    required this.birdTypes,
    required this.business,
  });

  final String id;
  final String name;
  final String? ownerName;
  final String? address;
  final String? phone;

  /// BirdType codes plus optionally [hatcheryCode].
  final Set<String> birdTypes;
  final FarmBusiness business;

  bool get hasHatchery => birdTypes.contains(hatcheryCode);
  bool get hasEggs => birdTypes
      .where((c) => c != hatcheryCode)
      .map(BirdType.fromCode)
      .any((b) => b.eggs);

  List<BirdType> get birds => BirdType.values.where((b) => birdTypes.contains(b.code)).toList();

  factory Farm.fromMap(Map<String, Object?> m) => Farm(
        id: m['id'] as String,
        name: m['name'] as String,
        ownerName: _s(m['ownerName']),
        address: _s(m['address']),
        phone: _s(m['phone']),
        birdTypes: (m['birdTypes'] as String? ?? '')
            .split(',')
            .where((e) => e.isNotEmpty)
            .toSet(),
        business: FarmBusiness.fromCode(m['business'] as String? ?? 'own'),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'ownerName': _blankToNull(ownerName),
        'address': _blankToNull(address),
        'phone': _blankToNull(phone),
        'birdTypes': birdTypes.join(','),
        'business': business.code,
      };
}

class Batch {
  Batch({
    required this.id,
    this.farmId,
    required this.name,
    required this.birdType,
    this.breed,
    required this.businessMode,
    this.companyName,
    required this.startDate,
    this.startAgeDays = 1,
    required this.initialCount,
    this.bonusCount = 0,
    this.chickPrice,
    this.supplier,
    this.shed,
    this.status = BatchStatus.active,
    this.closedAt,
    this.firstEggDate,
    this.notes,
    this.sourceHatchBatchId,
    this.createdAt,
  });

  final String id;
  final String? farmId;
  final String name;
  final BirdType birdType;
  final String? breed;
  final BusinessMode businessMode;
  final String? companyName;
  final DateTime startDate;
  final int startAgeDays;
  final int initialCount;
  final int bonusCount;
  final double? chickPrice;
  final String? supplier;
  final String? shed;
  final BatchStatus status;
  final DateTime? closedAt;
  final DateTime? firstEggDate;
  final String? notes;
  final String? sourceHatchBatchId;
  final int? createdAt;

  bool get isContract => businessMode == BusinessMode.contract;
  bool get isActive => status == BatchStatus.active;
  int get startingBirds => initialCount + bonusCount;

  /// Age in days on [on] (defaults to today, or the close date if closed).
  int ageDays([DateTime? on]) {
    final end = dateOnly(on ?? closedAt ?? DateTime.now());
    return end.difference(dateOnly(startDate)).inDays + startAgeDays;
  }

  factory Batch.fromMap(Map<String, Object?> m) => Batch(
        id: m['id'] as String,
        farmId: _s(m['farmId']),
        name: m['name'] as String,
        birdType: BirdType.fromCode(m['birdType'] as String),
        breed: _s(m['breed']),
        businessMode: BusinessMode.fromCode(m['businessMode'] as String? ?? 'own'),
        companyName: _s(m['companyName']),
        startDate: parseDbDate(m['startDate'] as String),
        startAgeDays: _i(m['startAgeDays'], 1),
        initialCount: _i(m['initialCount']),
        bonusCount: _i(m['bonusCount']),
        chickPrice: _d(m['chickPrice']),
        supplier: _s(m['supplier']),
        shed: _s(m['shed']),
        status: BatchStatus.fromCode(m['status'] as String? ?? 'active'),
        closedAt: m['closedAt'] == null ? null : parseDbDate(m['closedAt'] as String),
        firstEggDate: m['firstEggDate'] == null ? null : parseDbDate(m['firstEggDate'] as String),
        notes: _s(m['notes']),
        sourceHatchBatchId: _s(m['sourceHatchBatchId']),
        createdAt: _iN(m['createdAt']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'farmId': farmId,
        'name': name.trim(),
        'birdType': birdType.code,
        'breed': _blankToNull(breed),
        'businessMode': businessMode.code,
        'companyName': _blankToNull(companyName),
        'startDate': dbDate(startDate),
        'startAgeDays': startAgeDays,
        'initialCount': initialCount,
        'bonusCount': bonusCount,
        'chickPrice': chickPrice,
        'supplier': _blankToNull(supplier),
        'shed': _blankToNull(shed),
        'status': status.code,
        'closedAt': closedAt == null ? null : dbDate(closedAt!),
        'firstEggDate': firstEggDate == null ? null : dbDate(firstEggDate!),
        'notes': _blankToNull(notes),
        'sourceHatchBatchId': sourceHatchBatchId,
        if (createdAt != null) 'createdAt': createdAt,
      };

  Batch copyWith({
    BatchStatus? status,
    DateTime? closedAt,
    DateTime? firstEggDate,
    String? notes,
  }) =>
      Batch(
        id: id,
        farmId: farmId,
        name: name,
        birdType: birdType,
        breed: breed,
        businessMode: businessMode,
        companyName: companyName,
        startDate: startDate,
        startAgeDays: startAgeDays,
        initialCount: initialCount,
        bonusCount: bonusCount,
        chickPrice: chickPrice,
        supplier: supplier,
        shed: shed,
        status: status ?? this.status,
        closedAt: closedAt ?? this.closedAt,
        firstEggDate: firstEggDate ?? this.firstEggDate,
        notes: notes ?? this.notes,
        sourceHatchBatchId: sourceHatchBatchId,
        createdAt: createdAt,
      );
}

class DailyLog {
  DailyLog({
    required this.id,
    required this.batchId,
    required this.date,
    this.deaths = 0,
    this.deathReason,
    this.culls = 0,
    this.feedKg = 0,
    this.feedType,
    this.waterL,
    this.eggsCollected = 0,
    this.eggsBroken = 0,
    this.avgWeightG,
    this.temperature,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String batchId;
  final DateTime date;
  final int deaths;
  final String? deathReason;
  final int culls;
  final double feedKg;
  final String? feedType;
  final double? waterL;
  final int eggsCollected;
  final int eggsBroken;
  final double? avgWeightG;
  final double? temperature;
  final String? notes;
  final int? createdAt;

  int get goodEggs => eggsCollected - eggsBroken;

  factory DailyLog.fromMap(Map<String, Object?> m) => DailyLog(
        id: m['id'] as String,
        batchId: m['batchId'] as String,
        date: parseDbDate(m['date'] as String),
        deaths: _i(m['deaths']),
        deathReason: _s(m['deathReason']),
        culls: _i(m['culls']),
        feedKg: _d(m['feedKg']) ?? 0,
        feedType: _s(m['feedType']),
        waterL: _d(m['waterL']),
        eggsCollected: _i(m['eggsCollected']),
        eggsBroken: _i(m['eggsBroken']),
        avgWeightG: _d(m['avgWeightG']),
        temperature: _d(m['temperature']),
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'batchId': batchId,
        'date': dbDate(date),
        'deaths': deaths,
        'deathReason': deaths > 0 ? deathReason : null,
        'culls': culls,
        'feedKg': feedKg,
        'feedType': feedType,
        'waterL': waterL,
        'eggsCollected': eggsCollected,
        'eggsBroken': eggsBroken,
        'avgWeightG': avgWeightG,
        'temperature': temperature,
        'notes': _blankToNull(notes),
        if (createdAt != null) 'createdAt': createdAt,
      };
}

class Expense {
  Expense({
    required this.id,
    this.batchId,
    required this.date,
    required this.category,
    required this.amount,
    this.quantity,
    this.unit,
    this.unitPrice,
    this.feedKg,
    this.supplier,
    this.paymentMethod = PaymentMethod.cash,
    this.isCompanySupplied = false,
    this.notes,
    this.createdAt,
    this.hatchBatchId,
    this.feedType,
  });

  final String id;

  /// Feed purchases: স্টার্টার / গ্রোয়ার / ফিনিশার / লেয়ার (null if not given).
  final String? feedType;

  /// null = general farm expense (not tied to a batch).
  final String? batchId;

  /// Set for hatchery costs (with batchId null), and for the chick cost of a
  /// batch whose chicks came from the farm's own hatchery (with batchId set).
  final String? hatchBatchId;

  /// Chicks moved from the farm's own hatchery into a batch: counts in the
  /// batch's cost, but is not new money spent by the farm.
  bool get isInternalTransfer =>
      category == ExpenseCategory.chicks && hatchBatchId != null && batchId != null;
  final DateTime date;
  final ExpenseCategory category;
  final double amount;
  final double? quantity;
  final String? unit;
  final double? unitPrice;

  /// Feed added to stock by this record (kg), for feed purchases.
  final double? feedKg;
  final String? supplier;
  final PaymentMethod paymentMethod;

  /// Supplied by the contract company: tracked for quantity, not the farmer's cost.
  final bool isCompanySupplied;
  final String? notes;
  final int? createdAt;

  factory Expense.fromMap(Map<String, Object?> m) => Expense(
        id: m['id'] as String,
        batchId: _s(m['batchId']),
        date: parseDbDate(m['date'] as String),
        category: ExpenseCategory.fromCode(m['category'] as String),
        amount: _d(m['amount']) ?? 0,
        quantity: _d(m['quantity']),
        unit: _s(m['unit']),
        unitPrice: _d(m['unitPrice']),
        feedKg: _d(m['feedKg']),
        supplier: _s(m['supplier']),
        paymentMethod: PaymentMethod.fromCode(m['paymentMethod'] as String? ?? 'cash'),
        isCompanySupplied: _i(m['isCompanySupplied']) == 1,
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
        hatchBatchId: _s(m['hatchBatchId']),
        feedType: _s(m['feedType']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'batchId': batchId,
        'date': dbDate(date),
        'category': category.code,
        'amount': amount,
        'quantity': quantity,
        'unit': unit,
        'unitPrice': unitPrice,
        'feedKg': feedKg,
        'supplier': _blankToNull(supplier),
        'paymentMethod': paymentMethod.code,
        'isCompanySupplied': isCompanySupplied ? 1 : 0,
        'notes': _blankToNull(notes),
        'hatchBatchId': hatchBatchId,
        'feedType': feedType,
        if (createdAt != null) 'createdAt': createdAt,
      };
}

class Income {
  Income({
    required this.id,
    this.batchId,
    required this.date,
    required this.category,
    this.quantity,
    this.unit,
    this.pieces,
    this.birdCount,
    this.weightKg,
    this.rate,
    required this.amount,
    this.buyer,
    this.paymentMethod = PaymentMethod.cash,
    this.eggKind,
    this.notes,
    this.createdAt,
    this.hatchBatchId,
  });

  final String id;
  final String? batchId;

  /// Set for chick sales from the hatchery.
  final String? hatchBatchId;
  final DateTime date;
  final IncomeCategory category;

  /// Quantity in the chosen [unit] (e.g. 50 trays).
  final double? quantity;
  final String? unit;

  /// Eggs sold, converted to pieces.
  final int? pieces;

  /// Birds that left the flock with this sale.
  final int? birdCount;
  final double? weightKg;
  final double? rate;
  final double amount;
  final String? buyer;
  final PaymentMethod paymentMethod;
  final String? eggKind;
  final String? notes;
  final int? createdAt;

  factory Income.fromMap(Map<String, Object?> m) => Income(
        id: m['id'] as String,
        batchId: _s(m['batchId']),
        date: parseDbDate(m['date'] as String),
        category: IncomeCategory.fromCode(m['category'] as String),
        quantity: _d(m['quantity']),
        unit: _s(m['unit']),
        pieces: _iN(m['pieces']),
        birdCount: _iN(m['birdCount']),
        weightKg: _d(m['weightKg']),
        rate: _d(m['rate']),
        amount: _d(m['amount']) ?? 0,
        buyer: _s(m['buyer']),
        paymentMethod: PaymentMethod.fromCode(m['paymentMethod'] as String? ?? 'cash'),
        eggKind: _s(m['eggKind']),
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
        hatchBatchId: _s(m['hatchBatchId']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'batchId': batchId,
        'date': dbDate(date),
        'category': category.code,
        'quantity': quantity,
        'unit': unit,
        'pieces': pieces,
        'birdCount': birdCount,
        'weightKg': weightKg,
        'rate': rate,
        'amount': amount,
        'buyer': _blankToNull(buyer),
        'paymentMethod': paymentMethod.code,
        'eggKind': eggKind,
        'notes': _blankToNull(notes),
        'hatchBatchId': hatchBatchId,
        if (createdAt != null) 'createdAt': createdAt,
      };
}

enum VaccineStatus {
  pending('pending', 'বাকি'),
  done('done', 'দেওয়া'),
  skipped('skipped', 'বাদ');

  const VaccineStatus(this.code, this.label);
  final String code;
  final String label;

  static VaccineStatus fromCode(String code) =>
      VaccineStatus.values.firstWhere((s) => s.code == code, orElse: () => VaccineStatus.pending);
}

class Vaccination {
  Vaccination({
    required this.id,
    required this.batchId,
    required this.name,
    this.disease,
    required this.dayOfAge,
    required this.dueDate,
    this.givenDate,
    this.status = VaccineStatus.pending,
    this.method,
    this.expenseId,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String batchId;
  final String name;
  final String? disease;

  /// Bird age (days) the dose is planned for.
  final int dayOfAge;
  final DateTime dueDate;
  final DateTime? givenDate;
  final VaccineStatus status;
  final String? method;

  /// Expense created for this dose's cost, if any.
  final String? expenseId;
  final String? notes;
  final int? createdAt;

  bool get isPending => status == VaccineStatus.pending;

  /// Pending and due on or before [today].
  bool isDue(DateTime today) => isPending && !dateOnly(dueDate).isAfter(dateOnly(today));

  bool isOverdue(DateTime today) => isPending && dateOnly(dueDate).isBefore(dateOnly(today));

  factory Vaccination.fromMap(Map<String, Object?> m) => Vaccination(
        id: m['id'] as String,
        batchId: m['batchId'] as String,
        name: m['name'] as String,
        disease: _s(m['disease']),
        dayOfAge: _i(m['dayOfAge']),
        dueDate: parseDbDate(m['dueDate'] as String),
        givenDate: m['givenDate'] == null ? null : parseDbDate(m['givenDate'] as String),
        status: VaccineStatus.fromCode(m['status'] as String? ?? 'pending'),
        method: _s(m['method']),
        expenseId: _s(m['expenseId']),
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'batchId': batchId,
        'name': name.trim(),
        'disease': _blankToNull(disease),
        'dayOfAge': dayOfAge,
        'dueDate': dbDate(dueDate),
        'givenDate': givenDate == null ? null : dbDate(givenDate!),
        'status': status.code,
        'method': _blankToNull(method),
        'expenseId': expenseId,
        'notes': _blankToNull(notes),
        if (createdAt != null) 'createdAt': createdAt,
      };

  /// Copy with a new status. [givenDate] and [expenseId] are replaced as
  /// given (pass null to clear them).
  Vaccination withStatus(
    VaccineStatus status, {
    DateTime? givenDate,
    String? expenseId,
    String? method,
    String? notes,
    DateTime? dueDate,
    int? dayOfAge,
  }) =>
      Vaccination(
        id: id,
        batchId: batchId,
        name: name,
        disease: disease,
        dayOfAge: dayOfAge ?? this.dayOfAge,
        dueDate: dueDate ?? this.dueDate,
        givenDate: givenDate,
        status: status,
        method: method ?? this.method,
        expenseId: expenseId,
        notes: notes ?? this.notes,
        createdAt: createdAt,
      );
}

class Medication {
  Medication({
    required this.id,
    required this.batchId,
    required this.name,
    this.reason,
    required this.startDate,
    this.days = 1,
    this.dose,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String batchId;
  final String name;
  final String? reason;
  final DateTime startDate;
  final int days;
  final String? dose;
  final String? notes;
  final int? createdAt;

  DateTime get endDate => startDate.add(Duration(days: days - 1));

  /// Still being given on [today].
  bool isRunning(DateTime today) {
    final t = dateOnly(today);
    return !t.isBefore(dateOnly(startDate)) && !t.isAfter(dateOnly(endDate));
  }

  factory Medication.fromMap(Map<String, Object?> m) => Medication(
        id: m['id'] as String,
        batchId: m['batchId'] as String,
        name: m['name'] as String,
        reason: _s(m['reason']),
        startDate: parseDbDate(m['startDate'] as String),
        days: _i(m['days'], 1),
        dose: _s(m['dose']),
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'batchId': batchId,
        'name': name.trim(),
        'reason': _blankToNull(reason),
        'startDate': dbDate(startDate),
        'days': days < 1 ? 1 : days,
        'dose': _blankToNull(dose),
        'notes': _blankToNull(notes),
        if (createdAt != null) 'createdAt': createdAt,
      };
}

/// Species that can be hatched, with incubation length and candling days.
enum HatchSpecies {
  chicken('chicken', 'মুরগি', '২১ দিনে ফোটে', 21, 7, 14, 'assets/svg/hen-deshi.svg', BirdType.deshi),
  duck('duck', 'হাঁস', '২৮ দিনে (মাসকোভি ৩৫)', 28, 7, 14, 'assets/svg/duck.svg', BirdType.duck),
  muscovy('muscovy', 'মাসকোভি হাঁস', '৩৫ দিন', 35, 7, 14, 'assets/svg/duck.svg', BirdType.duck),
  quail('quail', 'কোয়েল', '১৭-১৮ দিন', 18, 5, 12, 'assets/svg/quail.svg', BirdType.quail),
  turkey('turkey', 'টার্কি', '২৮ দিন', 28, 7, 14, 'assets/svg/turkey.svg', BirdType.turkey);

  const HatchSpecies(this.code, this.label, this.hint, this.days, this.candle1Day, this.candle2Day,
      this.asset, this.birdType);
  final String code;
  final String label;
  final String hint;
  final int days;
  final int candle1Day;
  final int candle2Day;
  final String asset;

  /// Bird type used when hatched chicks start a new batch.
  final BirdType birdType;

  static HatchSpecies fromCode(String code) =>
      HatchSpecies.values.firstWhere((s) => s.code == code, orElse: () => HatchSpecies.chicken);
}

enum HatchStep { candle1, candle2, hatch, done }

class HatchBatch {
  HatchBatch({
    required this.id,
    required this.name,
    required this.species,
    required this.incubationDays,
    this.ownEggs = false,
    this.sourceBatchId,
    this.supplier,
    required this.eggCount,
    this.eggPrice,
    required this.setDate,
    this.method,
    this.candle1Day = 7,
    this.candle2Day = 14,
    this.candle1Date,
    this.infertile,
    this.candle2Date,
    this.deadEmbryo,
    this.hatchDate,
    this.hatched,
    this.weak,
    this.notes,
    this.createdAt,
  });

  final String id;
  final String name;
  final HatchSpecies species;
  final int incubationDays;

  /// Eggs from one of the farm's own batches (taken out of its egg stock).
  final bool ownEggs;
  final String? sourceBatchId;
  final String? supplier;
  final int eggCount;
  final double? eggPrice;
  final DateTime setDate;
  final String? method;
  final int candle1Day;
  final int candle2Day;

  final DateTime? candle1Date;
  final int? infertile;
  final DateTime? candle2Date;
  final int? deadEmbryo;
  final DateTime? hatchDate;
  final int? hatched;
  final int? weak;
  final String? notes;
  final int? createdAt;

  DateTime get candle1Due => dateOnly(setDate).add(Duration(days: candle1Day));
  DateTime get candle2Due => dateOnly(setDate).add(Duration(days: candle2Day));
  DateTime get expectedHatch => dateOnly(setDate).add(Duration(days: incubationDays));

  bool get isDone => hatchDate != null;

  /// Fertile eggs after the first candling (null before it).
  int? get fertile => infertile == null ? null : eggCount - infertile!;

  /// Live embryos after the second candling (null before it).
  int? get aliveEmbryos {
    final f = fertile ?? eggCount;
    return deadEmbryo == null ? null : f - deadEmbryo!;
  }

  /// Eggs still in the incubator.
  int get eggsInIncubator => isDone ? 0 : (aliveEmbryos ?? fertile ?? eggCount);

  HatchStep get nextStep {
    if (isDone) return HatchStep.done;
    if (candle1Date == null) return HatchStep.candle1;
    if (candle2Date == null) return HatchStep.candle2;
    return HatchStep.hatch;
  }

  DateTime? get nextStepDue => switch (nextStep) {
        HatchStep.candle1 => candle1Due,
        HatchStep.candle2 => candle2Due,
        HatchStep.hatch => expectedHatch,
        HatchStep.done => null,
      };

  /// Days since the eggs were set (0 on the setting day).
  int dayOf(DateTime today) => dateOnly(today).difference(dateOnly(setDate)).inDays;

  double? get fertilityPct => fertile == null || eggCount == 0 ? null : fertile! * 100 / eggCount;
  double? get hatchPct => hatched == null || eggCount == 0 ? null : hatched! * 100 / eggCount;
  double? get hatchOfFertilePct {
    final f = fertile;
    return hatched == null || f == null || f == 0 ? null : hatched! * 100 / f;
  }

  factory HatchBatch.fromMap(Map<String, Object?> m) {
    DateTime? d(String k) => m[k] == null ? null : parseDbDate(m[k] as String);
    return HatchBatch(
      id: m['id'] as String,
      name: m['name'] as String,
      species: HatchSpecies.fromCode(m['species'] as String),
      incubationDays: _i(m['incubationDays'], 21),
      ownEggs: m['eggSource'] == 'own',
      sourceBatchId: _s(m['sourceBatchId']),
      supplier: _s(m['supplier']),
      eggCount: _i(m['eggCount']),
      eggPrice: _d(m['eggPrice']),
      setDate: parseDbDate(m['setDate'] as String),
      method: _s(m['method']),
      candle1Day: _i(m['candle1Day'], 7),
      candle2Day: _i(m['candle2Day'], 14),
      candle1Date: d('candle1Date'),
      infertile: _iN(m['infertile']),
      candle2Date: d('candle2Date'),
      deadEmbryo: _iN(m['deadEmbryo']),
      hatchDate: d('hatchDate'),
      hatched: _iN(m['hatched']),
      weak: _iN(m['weak']),
      notes: _s(m['notes']),
      createdAt: _iN(m['createdAt']),
    );
  }

  Map<String, Object?> toMap() {
    String? d(DateTime? v) => v == null ? null : dbDate(v);
    return {
      'id': id,
      'name': name,
      'species': species.code,
      'incubationDays': incubationDays,
      'eggSource': ownEggs ? 'own' : 'bought',
      'sourceBatchId': ownEggs ? sourceBatchId : null,
      'supplier': _blankToNull(supplier),
      'eggCount': eggCount,
      'eggPrice': eggPrice,
      'setDate': dbDate(setDate),
      'method': method,
      'candle1Day': candle1Day,
      'candle2Day': candle2Day,
      'candle1Date': d(candle1Date),
      'infertile': infertile,
      'candle2Date': d(candle2Date),
      'deadEmbryo': deadEmbryo,
      'hatchDate': d(hatchDate),
      'hatched': hatched,
      'weak': weak,
      'notes': _blankToNull(notes),
      if (createdAt != null) 'createdAt': createdAt,
    };
  }

  /// Copy with step results. Each pair is replaced only when its date is given.
  HatchBatch withStep({
    DateTime? candle1Date,
    int? infertile,
    DateTime? candle2Date,
    int? deadEmbryo,
    DateTime? hatchDate,
    int? hatched,
    int? weak,
  }) =>
      HatchBatch(
        id: id,
        name: name,
        species: species,
        incubationDays: incubationDays,
        ownEggs: ownEggs,
        sourceBatchId: sourceBatchId,
        supplier: supplier,
        eggCount: eggCount,
        eggPrice: eggPrice,
        setDate: setDate,
        method: method,
        candle1Day: candle1Day,
        candle2Day: candle2Day,
        candle1Date: candle1Date ?? this.candle1Date,
        infertile: candle1Date != null ? infertile : this.infertile,
        candle2Date: candle2Date ?? this.candle2Date,
        deadEmbryo: candle2Date != null ? deadEmbryo : this.deadEmbryo,
        hatchDate: hatchDate ?? this.hatchDate,
        hatched: hatchDate != null ? hatched : this.hatched,
        weak: hatchDate != null ? weak : this.weak,
        notes: notes,
        createdAt: createdAt,
      );
}


enum StockKind { egg, feed }

enum StockReason {
  ownUse('own_use', 'নিজের ব্যবহার'),
  damaged('damaged', 'ভাঙা / নষ্ট'),
  adjust('adjust', 'সমন্বয়');

  const StockReason(this.code, this.label);
  final String code;
  final String label;

  static StockReason fromCode(String c) =>
      StockReason.values.firstWhere((r) => r.code == c, orElse: () => StockReason.adjust);
}

/// A manual change to egg or feed stock. [quantity] is pieces (eggs) or kg
/// (feed), negative when stock goes down.
class StockMove {
  StockMove({
    required this.id,
    required this.kind,
    required this.date,
    required this.quantity,
    required this.reason,
    this.batchId,
    this.feedType,
    this.notes,
    this.createdAt,
  });

  final String id;
  final StockKind kind;
  final DateTime date;
  final double quantity;
  final StockReason reason;
  final String? batchId;
  final String? feedType;
  final String? notes;
  final int? createdAt;

  factory StockMove.fromMap(Map<String, Object?> m) => StockMove(
        id: m['id'] as String,
        kind: m['kind'] == 'feed' ? StockKind.feed : StockKind.egg,
        date: parseDbDate(m['date'] as String),
        quantity: _d(m['quantity']) ?? 0,
        reason: StockReason.fromCode(m['reason'] as String),
        batchId: _s(m['batchId']),
        feedType: _s(m['feedType']),
        notes: _s(m['notes']),
        createdAt: _iN(m['createdAt']),
      );

  Map<String, Object?> toMap() => {
        'id': id,
        'kind': kind.name,
        'date': dbDate(date),
        'quantity': quantity,
        'reason': reason.code,
        'batchId': batchId,
        'feedType': feedType,
        'notes': _blankToNull(notes),
        if (createdAt != null) 'createdAt': createdAt,
      };
}
