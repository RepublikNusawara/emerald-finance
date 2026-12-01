/// Static reference data for registration & profile.
library;

class Country {
  const Country(this.code, this.name, this.currency);

  /// ISO 3166-1 alpha-2.
  final String code;
  final String name;

  /// Default ISO 4217 currency for this country.
  final String currency;

  String localName(String lang) =>
      lang == 'id' ? (LocaleData.countryNamesId[code] ?? name) : name;

  /// Regional-indicator flag emoji built from the ISO code.
  String get flag => String.fromCharCodes(
        code.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 65),
      );
}

class Currency {
  const Currency(this.code, this.name, this.symbol);
  final String code;
  final String name;
  final String symbol;

  String localName(String lang) =>
      lang == 'id' ? (LocaleData.currencyNamesId[code] ?? name) : name;
}

class AppLanguage {
  const AppLanguage(this.code, this.name);
  final String code;
  final String name;
}

abstract final class LocaleData {
  static const List<Country> countries = [
    Country('AR', 'Argentina', 'ARS'),
    Country('AU', 'Australia', 'AUD'),
    Country('AT', 'Austria', 'EUR'),
    Country('BD', 'Bangladesh', 'BDT'),
    Country('BE', 'Belgium', 'EUR'),
    Country('BR', 'Brazil', 'BRL'),
    Country('BN', 'Brunei', 'BND'),
    Country('KH', 'Cambodia', 'KHR'),
    Country('CA', 'Canada', 'CAD'),
    Country('CL', 'Chile', 'CLP'),
    Country('CN', 'China', 'CNY'),
    Country('CO', 'Colombia', 'COP'),
    Country('CZ', 'Czechia', 'CZK'),
    Country('DK', 'Denmark', 'DKK'),
    Country('EG', 'Egypt', 'EGP'),
    Country('FI', 'Finland', 'EUR'),
    Country('FR', 'France', 'EUR'),
    Country('DE', 'Germany', 'EUR'),
    Country('GR', 'Greece', 'EUR'),
    Country('HK', 'Hong Kong', 'HKD'),
    Country('HU', 'Hungary', 'HUF'),
    Country('IN', 'India', 'INR'),
    Country('ID', 'Indonesia', 'IDR'),
    Country('IE', 'Ireland', 'EUR'),
    Country('IL', 'Israel', 'ILS'),
    Country('IT', 'Italy', 'EUR'),
    Country('JP', 'Japan', 'JPY'),
    Country('KE', 'Kenya', 'KES'),
    Country('KR', 'South Korea', 'KRW'),
    Country('KW', 'Kuwait', 'KWD'),
    Country('LA', 'Laos', 'LAK'),
    Country('MY', 'Malaysia', 'MYR'),
    Country('MX', 'Mexico', 'MXN'),
    Country('MA', 'Morocco', 'MAD'),
    Country('MM', 'Myanmar', 'MMK'),
    Country('NL', 'Netherlands', 'EUR'),
    Country('NZ', 'New Zealand', 'NZD'),
    Country('NG', 'Nigeria', 'NGN'),
    Country('NO', 'Norway', 'NOK'),
    Country('PK', 'Pakistan', 'PKR'),
    Country('PE', 'Peru', 'PEN'),
    Country('PH', 'Philippines', 'PHP'),
    Country('PL', 'Poland', 'PLN'),
    Country('PT', 'Portugal', 'EUR'),
    Country('QA', 'Qatar', 'QAR'),
    Country('RO', 'Romania', 'RON'),
    Country('SA', 'Saudi Arabia', 'SAR'),
    Country('SG', 'Singapore', 'SGD'),
    Country('ZA', 'South Africa', 'ZAR'),
    Country('ES', 'Spain', 'EUR'),
    Country('LK', 'Sri Lanka', 'LKR'),
    Country('SE', 'Sweden', 'SEK'),
    Country('CH', 'Switzerland', 'CHF'),
    Country('TW', 'Taiwan', 'TWD'),
    Country('TH', 'Thailand', 'THB'),
    Country('TL', 'Timor-Leste', 'USD'),
    Country('TR', 'Türkiye', 'TRY'),
    Country('AE', 'United Arab Emirates', 'AED'),
    Country('GB', 'United Kingdom', 'GBP'),
    Country('US', 'United States', 'USD'),
    Country('VN', 'Vietnam', 'VND'),
  ];

  static const List<Currency> currencies = [
    Currency('AED', 'UAE Dirham', 'د.إ'),
    Currency('ARS', 'Argentine Peso', r'$'),
    Currency('AUD', 'Australian Dollar', r'A$'),
    Currency('BDT', 'Bangladeshi Taka', '৳'),
    Currency('BND', 'Brunei Dollar', r'B$'),
    Currency('BRL', 'Brazilian Real', r'R$'),
    Currency('CAD', 'Canadian Dollar', r'C$'),
    Currency('CHF', 'Swiss Franc', 'CHF'),
    Currency('CLP', 'Chilean Peso', r'$'),
    Currency('CNY', 'Chinese Yuan', '¥'),
    Currency('COP', 'Colombian Peso', r'$'),
    Currency('CZK', 'Czech Koruna', 'Kč'),
    Currency('DKK', 'Danish Krone', 'kr'),
    Currency('EGP', 'Egyptian Pound', 'E£'),
    Currency('EUR', 'Euro', '€'),
    Currency('GBP', 'British Pound', '£'),
    Currency('HKD', 'Hong Kong Dollar', r'HK$'),
    Currency('HUF', 'Hungarian Forint', 'Ft'),
    Currency('IDR', 'Indonesian Rupiah', 'Rp'),
    Currency('ILS', 'Israeli Shekel', '₪'),
    Currency('INR', 'Indian Rupee', '₹'),
    Currency('JPY', 'Japanese Yen', '¥'),
    Currency('KES', 'Kenyan Shilling', 'KSh'),
    Currency('KHR', 'Cambodian Riel', '៛'),
    Currency('KRW', 'South Korean Won', '₩'),
    Currency('KWD', 'Kuwaiti Dinar', 'KD'),
    Currency('LAK', 'Lao Kip', '₭'),
    Currency('LKR', 'Sri Lankan Rupee', 'Rs'),
    Currency('MAD', 'Moroccan Dirham', 'MAD'),
    Currency('MMK', 'Myanmar Kyat', 'K'),
    Currency('MXN', 'Mexican Peso', r'$'),
    Currency('MYR', 'Malaysian Ringgit', 'RM'),
    Currency('NGN', 'Nigerian Naira', '₦'),
    Currency('NOK', 'Norwegian Krone', 'kr'),
    Currency('NZD', 'New Zealand Dollar', r'NZ$'),
    Currency('PEN', 'Peruvian Sol', 'S/'),
    Currency('PHP', 'Philippine Peso', '₱'),
    Currency('PKR', 'Pakistani Rupee', 'Rs'),
    Currency('PLN', 'Polish Złoty', 'zł'),
    Currency('QAR', 'Qatari Riyal', 'QR'),
    Currency('RON', 'Romanian Leu', 'lei'),
    Currency('SAR', 'Saudi Riyal', 'SR'),
    Currency('SEK', 'Swedish Krona', 'kr'),
    Currency('SGD', 'Singapore Dollar', r'S$'),
    Currency('THB', 'Thai Baht', '฿'),
    Currency('TRY', 'Turkish Lira', '₺'),
    Currency('TWD', 'New Taiwan Dollar', r'NT$'),
    Currency('USD', 'US Dollar', r'$'),
    Currency('VND', 'Vietnamese Dong', '₫'),
    Currency('ZAR', 'South African Rand', 'R'),
  ];

  /// Language names are shown in their own language on purpose.
  static const List<AppLanguage> languages = [
    AppLanguage('en', 'English'),
    AppLanguage('id', 'Bahasa Indonesia'),
  ];

  static const Map<String, String> countryNamesId = {
    'AR': 'Argentina',
    'AU': 'Australia',
    'AT': 'Austria',
    'BD': 'Bangladesh',
    'BE': 'Belgia',
    'BR': 'Brasil',
    'BN': 'Brunei',
    'KH': 'Kamboja',
    'CA': 'Kanada',
    'CL': 'Chili',
    'CN': 'Tiongkok',
    'CO': 'Kolombia',
    'CZ': 'Ceko',
    'DK': 'Denmark',
    'EG': 'Mesir',
    'FI': 'Finlandia',
    'FR': 'Prancis',
    'DE': 'Jerman',
    'GR': 'Yunani',
    'HK': 'Hong Kong',
    'HU': 'Hungaria',
    'IN': 'India',
    'ID': 'Indonesia',
    'IE': 'Irlandia',
    'IL': 'Israel',
    'IT': 'Italia',
    'JP': 'Jepang',
    'KE': 'Kenya',
    'KR': 'Korea Selatan',
    'KW': 'Kuwait',
    'LA': 'Laos',
    'MY': 'Malaysia',
    'MX': 'Meksiko',
    'MA': 'Maroko',
    'MM': 'Myanmar',
    'NL': 'Belanda',
    'NZ': 'Selandia Baru',
    'NG': 'Nigeria',
    'NO': 'Norwegia',
    'PK': 'Pakistan',
    'PE': 'Peru',
    'PH': 'Filipina',
    'PL': 'Polandia',
    'PT': 'Portugal',
    'QA': 'Qatar',
    'RO': 'Rumania',
    'SA': 'Arab Saudi',
    'SG': 'Singapura',
    'ZA': 'Afrika Selatan',
    'ES': 'Spanyol',
    'LK': 'Sri Lanka',
    'SE': 'Swedia',
    'CH': 'Swiss',
    'TW': 'Taiwan',
    'TH': 'Thailand',
    'TL': 'Timor Leste',
    'TR': 'Turki',
    'AE': 'Uni Emirat Arab',
    'GB': 'Inggris Raya',
    'US': 'Amerika Serikat',
    'VN': 'Vietnam',
  };

  static const Map<String, String> currencyNamesId = {
    'AED': 'Dirham UEA',
    'ARS': 'Peso Argentina',
    'AUD': 'Dolar Australia',
    'BDT': 'Taka Bangladesh',
    'BND': 'Dolar Brunei',
    'BRL': 'Real Brasil',
    'CAD': 'Dolar Kanada',
    'CHF': 'Franc Swiss',
    'CLP': 'Peso Chili',
    'CNY': 'Yuan Tiongkok',
    'COP': 'Peso Kolombia',
    'CZK': 'Koruna Ceko',
    'DKK': 'Krone Denmark',
    'EGP': 'Pound Mesir',
    'EUR': 'Euro',
    'GBP': 'Pound Inggris',
    'HKD': 'Dolar Hong Kong',
    'HUF': 'Forint Hungaria',
    'IDR': 'Rupiah Indonesia',
    'ILS': 'Shekel Israel',
    'INR': 'Rupee India',
    'JPY': 'Yen Jepang',
    'KES': 'Shilling Kenya',
    'KHR': 'Riel Kamboja',
    'KRW': 'Won Korea Selatan',
    'KWD': 'Dinar Kuwait',
    'LAK': 'Kip Laos',
    'LKR': 'Rupee Sri Lanka',
    'MAD': 'Dirham Maroko',
    'MMK': 'Kyat Myanmar',
    'MXN': 'Peso Meksiko',
    'MYR': 'Ringgit Malaysia',
    'NGN': 'Naira Nigeria',
    'NOK': 'Krone Norwegia',
    'NZD': 'Dolar Selandia Baru',
    'PEN': 'Sol Peru',
    'PHP': 'Peso Filipina',
    'PKR': 'Rupee Pakistan',
    'PLN': 'Zloty Polandia',
    'QAR': 'Riyal Qatar',
    'RON': 'Leu Rumania',
    'SAR': 'Riyal Saudi',
    'SEK': 'Krona Swedia',
    'SGD': 'Dolar Singapura',
    'THB': 'Baht Thailand',
    'TRY': 'Lira Turki',
    'TWD': 'Dolar Taiwan Baru',
    'USD': 'Dolar AS',
    'VND': 'Dong Vietnam',
    'ZAR': 'Rand Afrika Selatan',
  };

  static Country? country(String? code) {
    if (code == null) return null;
    for (final c in countries) {
      if (c.code == code) return c;
    }
    return null;
  }

  static Currency? currency(String? code) {
    if (code == null) return null;
    for (final c in currencies) {
      if (c.code == code) return c;
    }
    return null;
  }

  static AppLanguage language(String? code) => languages.firstWhere(
        (l) => l.code == code,
        orElse: () => languages.first,
      );
}
