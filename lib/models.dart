import 'package:number_to_words_english/number_to_words_english.dart';

class UserAccount {
  final String username;
  final String passwordHash;
  final String role;

  const UserAccount({
    required this.username,
    required this.passwordHash,
    required this.role,
  });

  bool get isOwner => role.toLowerCase() == 'owner';

  Map<String, dynamic> toJson() => {
        'username': username,
        'passwordHash': passwordHash,
        'role': role,
      };

  factory UserAccount.fromJson(Map<String, dynamic> json) => UserAccount(
        username: json['username'] as String? ?? '',
        passwordHash: json['passwordHash'] as String? ?? '',
        role: json['role'] as String? ?? 'cashier',
      );
}

class ProductCatalogItem {
  final String name;
  final String hsnSac;
  final double gstPercent;
  final double defaultRate;

  const ProductCatalogItem({
    required this.name,
    required this.hsnSac,
    required this.gstPercent,
    required this.defaultRate,
  });

  String get uniqueKey =>
      '${name.toLowerCase().trim()}_${hsnSac.trim()}_${gstPercent.toInt()}_$defaultRate';

  Map<String, dynamic> toJson() => {
        'name': name,
        'hsnSac': hsnSac,
        'gstPercent': gstPercent,
        'defaultRate': defaultRate,
      };

  factory ProductCatalogItem.fromJson(Map<String, dynamic> json) =>
      ProductCatalogItem(
        name: json['name'] as String? ?? '',
        hsnSac: json['hsnSac']?.toString() ?? '',
        gstPercent: (json['gstPercent'] as num?)?.toDouble() ?? 18.0,
        defaultRate: (json['defaultRate'] as num?)?.toDouble() ?? 0.0,
      );
}

class PartyDetail {
  String name;
  String addressLine1;
  String city;
  String state;
  String stateCode;

  PartyDetail({
    required this.name,
    required this.addressLine1,
    required this.city,
    this.state = 'Tamilnadu',
    this.stateCode = '33',
  });

  Map<String, dynamic> toJson() => {
        'name': name,
        'addressLine1': addressLine1,
        'city': city,
        'state': state,
        'stateCode': stateCode,
      };

  factory PartyDetail.fromJson(Map<String, dynamic> json) => PartyDetail(
        name: json['name'] as String? ?? '',
        addressLine1: json['addressLine1'] as String? ?? '',
        city: json['city'] as String? ?? '',
        state: json['state'] as String? ?? 'Tamilnadu',
        stateCode: json['stateCode'] as String? ?? '33',
      );
}

class InvoiceItem {
  String productDescription;
  String hsnSac;
  int qty;
  double gstPercent;
  double rate;

  InvoiceItem({
    required this.productDescription,
    required this.hsnSac,
    required this.qty,
    required this.gstPercent,
    required this.rate,
  });

  double get grossAmount => qty * rate;
  double get taxAmount => grossAmount * (gstPercent / 100.0);
  double get totalValue => grossAmount + taxAmount;

  Map<String, dynamic> toJson() => {
        'productDescription': productDescription,
        'hsnSac': hsnSac,
        'qty': qty,
        'gstPercent': gstPercent,
        'rate': rate,
      };

  factory InvoiceItem.fromJson(Map<String, dynamic> json) => InvoiceItem(
        productDescription: json['productDescription'] as String? ?? '',
        hsnSac: json['hsnSac']?.toString() ?? '',
        qty: (json['qty'] as num?)?.toInt() ?? 1,
        gstPercent: (json['gstPercent'] as num?)?.toDouble() ?? 18.0,
        rate: (json['rate'] as num?)?.toDouble() ?? 0.0,
      );
}

class InvoiceData {
  String shopName;
  String shopAddr1;
  String shopAddr2;
  String shopAddr3;
  String shopGstin;
  String shopPhone;
  String sellerState;
  String sellerStateCode;
  String reverseCharges;
  String invoiceNo;
  String invoiceDate;
  PartyDetail billTo;
  PartyDetail deliveryTo;
  List<InvoiceItem> items;

  InvoiceData({
    this.shopName = 'SRI ANGALAMMAN TRADERS',
    this.shopAddr1 = '19/1 VOC Nagar 3rd Street',
    this.shopAddr2 = 'Ranganathapuram Extn, Kongu Main Road',
    this.shopAddr3 = 'Tiruppur - 641607.',
    this.shopGstin = '33CQUPS2316B1ZW',
    this.shopPhone = '9842026812',
    this.sellerState = 'Tamilnadu',
    this.sellerStateCode = '33',
    this.reverseCharges = 'No',
    required this.invoiceNo,
    required this.invoiceDate,
    required this.billTo,
    required this.deliveryTo,
    required this.items,
  });

  int get totalQty => items.fold(0, (sum, item) => sum + item.qty);
  double get totalGrossAmount => items.fold(0.0, (sum, item) => sum + item.grossAmount);
  double get totalTaxAmount => items.fold(0.0, (sum, item) => sum + item.taxAmount);
  double get totalInvoiceValue => items.fold(0.0, (sum, item) => sum + item.totalValue);
  int get roundoffValue => totalInvoiceValue.round();

  double _halfTaxForSlab(double slabPercent) {
    return items
        .where((item) => (item.gstPercent - slabPercent).abs() < 0.01)
        .fold(0.0, (sum, item) => sum + (item.taxAmount / 2.0));
  }

  double get cgst2_5 => _halfTaxForSlab(5.0);
  double get sgst2_5 => _halfTaxForSlab(5.0);
  double get cgst6 => _halfTaxForSlab(12.0);
  double get sgst6 => _halfTaxForSlab(12.0);
  double get cgst9 => _halfTaxForSlab(18.0);
  double get sgst9 => _halfTaxForSlab(18.0);

  String get amountInWords {
    if (roundoffValue == 0) return 'Zero Rupees Only';
    final raw = NumberToWordsEnglish.convert(roundoffValue);
    final titled = raw
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
        .join(' ');
    return '$titled Rupees Only';
  }

  Map<String, dynamic> toJson() => {
        'shopName': shopName,
        'shopAddr1': shopAddr1,
        'shopAddr2': shopAddr2,
        'shopAddr3': shopAddr3,
        'shopGstin': shopGstin,
        'shopPhone': shopPhone,
        'sellerState': sellerState,
        'sellerStateCode': sellerStateCode,
        'reverseCharges': reverseCharges,
        'invoiceNo': invoiceNo,
        'invoiceDate': invoiceDate,
        'billTo': billTo.toJson(),
        'deliveryTo': deliveryTo.toJson(),
        'items': items.map((e) => e.toJson()).toList(),
      };

  factory InvoiceData.fromJson(Map<String, dynamic> json) => InvoiceData(
        shopName: json['shopName'] as String? ?? 'SRI ANGALAMMAN TRADERS',
        shopAddr1: json['shopAddr1'] as String? ?? '19/1 VOC Nagar 3rd Street',
        shopAddr2: json['shopAddr2'] as String? ?? 'Ranganathapuram Extn, Kongu Main Road',
        shopAddr3: json['shopAddr3'] as String? ?? 'Tiruppur - 641607.',
        shopGstin: json['shopGstin'] as String? ?? '33CQUPS2316B1ZW',
        shopPhone: json['shopPhone'] as String? ?? '9842026812',
        sellerState: json['sellerState'] as String? ?? 'Tamilnadu',
        sellerStateCode: json['sellerStateCode'] as String? ?? '33',
        reverseCharges: json['reverseCharges'] as String? ?? 'No',
        invoiceNo: json['invoiceNo'] as String? ?? 'SAT-001',
        invoiceDate: json['invoiceDate'] as String? ?? '',
        billTo: json['billTo'] != null
            ? PartyDetail.fromJson(json['billTo'] as Map<String, dynamic>)
            : PartyDetail(name: '', addressLine1: '', city: ''),
        deliveryTo: json['deliveryTo'] != null
            ? PartyDetail.fromJson(json['deliveryTo'] as Map<String, dynamic>)
            : PartyDetail(name: '', addressLine1: '', city: ''),
        items: (json['items'] as List<dynamic>? ?? [])
            .map((e) => InvoiceItem.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}