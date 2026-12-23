import 'package:currency_converter/currency.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:watch_app/core/subscription/geo_pricing.dart';

void main() {
  group('GeoQuote.format', () {
    test('shows whole units in the local currency', () {
      const quote = GeoQuote(currency: 'NGN', rate: 1352.11);
      expect(quote.format(2.97), '₦4,016');
    });

    test('USD quotes render with a dollar sign', () {
      const quote = GeoQuote(currency: 'USD', rate: 1);
      expect(quote.format(5.09), r'$5');
    });
  });

  group('currency lookup', () {
    test('resolves the main African timezones', () {
      expect(currencyForTimezone('Africa/Lagos'), 'NGN');
      expect(currencyForTimezone('Africa/Nairobi'), 'KES');
      expect(currencyForTimezone('Africa/Johannesburg'), 'ZAR');
      expect(currencyForTimezone('Africa/Cairo'), 'EGP');
      expect(currencyForTimezone('Africa/Dar_es_Salaam'), 'TZS');
    });

    test('ignores non-African timezones', () {
      expect(currencyForTimezone('Europe/London'), isNull);
      expect(currencyForTimezone('America/New_York'), isNull);
      // Reunion is African but uses the euro, so it is deliberately unlisted.
      expect(currencyForTimezone('Indian/Reunion'), isNull);
    });

    test('matches a linked zone by its city tail', () {
      expect(currencyForTimezone('Africa/Asmera'), 'ERN');
    });

    test('falls back to the country code', () {
      expect(currencyForCountry('NG'), 'NGN');
      expect(currencyForCountry('ng'), 'NGN');
      expect(currencyForCountry('GB'), isNull);
    });

    test('resolves the country for the same zones', () {
      expect(countryForTimezone('Africa/Lagos'), 'NG');
      expect(countryForTimezone('Africa/Nairobi'), 'KE');
      expect(countryForTimezone('Africa/Asmera'), 'ER');
      expect(countryForTimezone('Europe/London'), isNull);
      expect(countryForTimezone('America/New_York'), isNull);
    });

    test('the zone tables cover the same zones and agree on currency', () {
      expect(
        kGeoTimezoneCountries.keys.toSet(),
        kGeoTimezoneCurrencies.keys.toSet(),
        reason: 'a zone with a currency but no country would price by locale',
      );
      final mismatched = <String>[];
      for (final entry in kGeoTimezoneCountries.entries) {
        final byCountry = kGeoCountryCurrencies[entry.value];
        final byZone = kGeoTimezoneCurrencies[entry.key];
        if (byCountry != byZone) {
          mismatched.add(
            '${entry.key} → ${entry.value}: $byZone vs $byCountry',
          );
        }
      }
      expect(mismatched, isEmpty);
    });

    test('an English (US) device in Lagos reports NG, not US', () {
      // The reported bug: locale said US, so the server quoted the overseas
      // tier to a device on African rails.
      expect(GeoPricing.countryHint('Africa/Lagos', 'US'), 'NG');
      expect(GeoPricing.countryHint('Africa/Nairobi', 'US'), 'KE');
      // A zone outside the served set keeps the locale as the only signal.
      expect(GeoPricing.countryHint('Europe/London', 'NG'), 'NG');
      expect(GeoPricing.countryHint(null, 'US'), 'US');
      expect(GeoPricing.countryHint('Africa/Lagos', null), 'NG');
    });

    test('every mapped currency exists in the converter', () {
      final supported = Currency.values.map((c) => c.name).toSet();
      final mapped = <String>{
        ...kGeoTimezoneCurrencies.values,
        ...kGeoCountryCurrencies.values,
      };
      final missing = mapped.where((c) => !supported.contains(c.toLowerCase()));
      expect(
        missing,
        isEmpty,
        reason: 'these currencies have no Currency enum entry: $missing',
      );
    });
  });
}
