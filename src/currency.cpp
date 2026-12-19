#include "currency.h"

#include <QDateTime>
#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonValue>
#include <QNetworkAccessManager>
#include <QNetworkReply>
#include <QNetworkRequest>
#include <QSettings>
#include <QTimer>
#include <QUrl>
#include <algorithm>
#include <cmath>

#ifdef OMACALC_HAVE_ICU
#include <unicode/ucurr.h>
#include <unicode/unistr.h>
#endif

namespace {
const char *url = "https://open.er-api.com/v6/latest/USD";
const char *lastUpdateKey = "Currency/lastUpdate";
const char *updatedKey = "Currency/updated";
const char *ratesKey = "Currency/rates";
const char *primaryKey = "Currency/primary";
const char *secondaryKey = "Currency/secondary";

// Lowercase and strip accents, so searching "dolar" finds "dólar".
QString folded(const QString &text) {
    const QString decomposed = text.normalized(QString::NormalizationForm_D);
    QString result;
    result.reserve(decomposed.size());
    for (const QChar character : decomposed) {
        if (character.category() != QChar::Mark_NonSpacing)
            result += character;
    }
    return result.toLower();
}
}

Currency::Currency(bool autoFetch, QObject *parent) : QObject(parent) {
    loadCache();
    QSettings settings;
    m_primary = settings.value(primaryKey, m_primary).toString();
    m_secondary = settings.value(secondaryKey, m_secondary).toString();
    if (!m_rates.contains(m_primary))
        m_primary = QStringLiteral("MXN");
    if (!m_rates.contains(m_secondary) || m_secondary == m_primary)
        m_secondary = QStringLiteral("USD");
    if (!autoFetch)
        return;

    m_manager = new QNetworkAccessManager(this);
    connect(m_manager, &QNetworkAccessManager::finished, this, &Currency::onFinished);
    m_dailyCheck = new QTimer(this);
    m_dailyCheck->setInterval(60 * 60 * 1000);
    connect(m_dailyCheck, &QTimer::timeout, this, &Currency::maybeRefresh);
    m_dailyCheck->start();
    maybeRefresh();
}

QHash<QString, double> Currency::fallbackRates() {
    // Rough values, used only before the first successful download. An API
    // that fails must never leave the converter showing an empty list.
    return {
        {QStringLiteral("USD"), 1.0}, {QStringLiteral("EUR"), 0.91},
        {QStringLiteral("MXN"), 19.5}, {QStringLiteral("GBP"), 0.76},
        {QStringLiteral("JPY"), 159.0}, {QStringLiteral("CAD"), 1.42},
        {QStringLiteral("CHF"), 0.84}, {QStringLiteral("BRL"), 5.5},
        {QStringLiteral("ARS"), 1050.0}, {QStringLiteral("COP"), 3900.0},
        {QStringLiteral("CLP"), 940.0}, {QStringLiteral("AUD"), 1.5},
        {QStringLiteral("CNY"), 6.65}, {QStringLiteral("INR"), 93.0},
        {QStringLiteral("KRW"), 1335.0}, {QStringLiteral("NZD"), 1.65}
    };
}

void Currency::loadCache() {
    m_rates = fallbackRates();
    QSettings settings;
    const QVariantMap saved = settings.value(ratesKey).toMap();
    if (!saved.isEmpty()) {
        QHash<QString, double> rates;
        for (auto it = saved.constBegin(); it != saved.constEnd(); ++it) {
            bool ok = false;
            const double value = it.value().toDouble(&ok);
            if (ok && value > 0 && std::isfinite(value))
                rates.insert(it.key(), value);
        }
        if (rates.contains(QStringLiteral("USD")))
            m_rates = rates;
    }
    m_updated = settings.value(updatedKey).toString();
    if (m_updated.isEmpty())
        m_offline = true;
}

void Currency::saveCache() {
    QVariantMap saved;
    for (auto it = m_rates.constBegin(); it != m_rates.constEnd(); ++it)
        saved.insert(it.key(), it.value());
    QSettings settings;
    settings.setValue(ratesKey, saved);
    settings.setValue(updatedKey, m_updated);
    settings.setValue(lastUpdateKey, QDate::currentDate().toString(Qt::ISODate));
    settings.setValue(primaryKey, m_primary);
    settings.setValue(secondaryKey, m_secondary);
    settings.sync();
}

bool Currency::isStale(const QDate &lastUpdate, const QDate &today) {
    return !lastUpdate.isValid() || lastUpdate != today;
}

void Currency::maybeRefresh() {
    if (m_loading || !m_manager)
        return;
    QSettings settings;
    const QDate last = QDate::fromString(
        settings.value(lastUpdateKey).toString(), Qt::ISODate);
    if (!isStale(last, QDate::currentDate()))
        return;
    refresh();
}

void Currency::refresh() {
    if (!m_manager || m_loading)
        return;
    m_loading = true;
    emit loadingChanged();
    QNetworkRequest request(QUrl(QString::fromLatin1(url)));
    request.setHeader(QNetworkRequest::UserAgentHeader, QStringLiteral("omacalc/1.0"));
    m_manager->get(request);
}

void Currency::onFinished(QNetworkReply *reply) {
    m_loading = false;
    emit loadingChanged();
    const QByteArray body = reply->readAll();
    const bool failed = reply->error() != QNetworkReply::NoError;
    reply->deleteLater();
    if (failed) {
        m_offline = true;
        emit ratesChanged();
        return;
    }

    const QJsonObject document = QJsonDocument::fromJson(body).object();
    if (document.value(QStringLiteral("result")).toString() != QStringLiteral("success")) {
        m_offline = true;
        emit ratesChanged();
        return;
    }
    const QJsonObject ratesObject = document.value(QStringLiteral("rates")).toObject();
    QHash<QString, double> rates;
    for (auto it = ratesObject.constBegin(); it != ratesObject.constEnd(); ++it) {
        const double value = it.value().toDouble();
        if (value > 0 && std::isfinite(value))
            rates.insert(it.key().toUpper(), value);
    }
    rates.insert(QStringLiteral("USD"), 1.0);
    if (!rates.contains(m_primary))
        m_primary = QStringLiteral("MXN");
    if (!rates.contains(m_secondary) || m_secondary == m_primary)
        m_secondary = QStringLiteral("USD");

    const QString updated = document.value(QStringLiteral("time_last_update_utc")).toString();
    applyRates(rates, updated.isEmpty() ? QDateTime::currentDateTimeUtc().toString(Qt::ISODate) : updated);
    m_offline = false;
    saveCache();
    emit primaryChanged();
    emit secondaryChanged();
}

void Currency::applyRates(const QHash<QString, double> &rates, const QString &updated) {
    m_rates = rates;
    m_updated = updated;
    emit ratesChanged();
}

QStringList Currency::codes() const {
    QStringList result = m_rates.keys();
    std::sort(result.begin(), result.end());
    return result;
}

QStringList Currency::filterCodes(const QString &query) const {
    const QString needleCode = query.trimmed().toUpper();
    const QString needleName = folded(query.trimmed());
    QStringList result;
    for (const QString &code : codes()) {
        if (needleCode.isEmpty() || code.startsWith(needleCode)
            || folded(name(code)).contains(needleName))
            result << code;
    }
    return result;
}

double Currency::rate() const {
    return convert(1.0, m_primary, m_secondary);
}

double Currency::convertWith(double amount, double fromRate, double toRate) {
    if (fromRate <= 0 || !std::isfinite(fromRate) || !std::isfinite(toRate))
        return qQNaN();
    return amount * toRate / fromRate;
}

double Currency::convert(double amount, const QString &from, const QString &to) const {
    if (!m_rates.contains(from) || !m_rates.contains(to))
        return qQNaN();
    return convertWith(amount, m_rates.value(from), m_rates.value(to));
}

void Currency::setPrimaryCode(const QString &code) {
    const QString upper = code.trimmed().toUpper();
    if (upper.isEmpty() || upper == m_primary || !m_rates.contains(upper))
        return;
    m_primary = upper;
    if (m_primary == m_secondary) {
        m_secondary = (m_primary == QStringLiteral("USD"))
            ? QStringLiteral("EUR") : QStringLiteral("USD");
        emit secondaryChanged();
    }
    saveCache();
    emit primaryChanged();
    emit ratesChanged();
}

void Currency::setSecondaryCode(const QString &code) {
    const QString upper = code.trimmed().toUpper();
    if (upper.isEmpty() || upper == m_secondary || !m_rates.contains(upper))
        return;
    m_secondary = upper;
    if (m_secondary == m_primary) {
        m_primary = (m_secondary == QStringLiteral("USD"))
            ? QStringLiteral("EUR") : QStringLiteral("USD");
        emit primaryChanged();
    }
    saveCache();
    emit secondaryChanged();
    emit ratesChanged();
}

void Currency::swap() {
    std::swap(m_primary, m_secondary);
    saveCache();
    emit primaryChanged();
    emit secondaryChanged();
    emit ratesChanged();
}

QString Currency::symbol(const QString &code) const {
    // Currency signs by code, from each currency home locale (ICU) with
    // hand-tuned overrides for ambiguous cases. Currencies whose only
    // symbol is the code itself (TMT, XDR, ZWG) fall through to the
    // generic sign.
    static const QHash<QString, QString> symbols = {
        {QStringLiteral("AED"), QStringLiteral("د.إ.")}, {QStringLiteral("AFN"), QStringLiteral("؋")}, {QStringLiteral("ALL"), QStringLiteral("L")},
        {QStringLiteral("AMD"), QStringLiteral("֏")}, {QStringLiteral("ANG"), QStringLiteral("ƒ")}, {QStringLiteral("AOA"), QStringLiteral("Kz")},
        {QStringLiteral("ARS"), QStringLiteral("$")}, {QStringLiteral("AUD"), QStringLiteral("A$")}, {QStringLiteral("AWG"), QStringLiteral("Afl.")},
        {QStringLiteral("AZN"), QStringLiteral("₼")}, {QStringLiteral("BAM"), QStringLiteral("КМ")}, {QStringLiteral("BBD"), QStringLiteral("$")},
        {QStringLiteral("BDT"), QStringLiteral("৳")}, {QStringLiteral("BGN"), QStringLiteral("лв")}, {QStringLiteral("BHD"), QStringLiteral("د.ب.")},
        {QStringLiteral("BIF"), QStringLiteral("FBu")}, {QStringLiteral("BMD"), QStringLiteral("$")}, {QStringLiteral("BND"), QStringLiteral("$")},
        {QStringLiteral("BOB"), QStringLiteral("Bs")}, {QStringLiteral("BRL"), QStringLiteral("R$")}, {QStringLiteral("BSD"), QStringLiteral("$")},
        {QStringLiteral("BTC"), QStringLiteral("₿")}, {QStringLiteral("BTN"), QStringLiteral("Nu.")}, {QStringLiteral("BWP"), QStringLiteral("P")},
        {QStringLiteral("BYN"), QStringLiteral("Br")}, {QStringLiteral("BZD"), QStringLiteral("$")}, {QStringLiteral("CAD"), QStringLiteral("CA$")},
        {QStringLiteral("CDF"), QStringLiteral("FC")}, {QStringLiteral("CHF"), QStringLiteral("Fr")}, {QStringLiteral("CLF"), QStringLiteral("UF")},
        {QStringLiteral("CLP"), QStringLiteral("$")}, {QStringLiteral("CNH"), QStringLiteral("¥")}, {QStringLiteral("CNY"), QStringLiteral("¥")},
        {QStringLiteral("COP"), QStringLiteral("$")}, {QStringLiteral("CRC"), QStringLiteral("₡")}, {QStringLiteral("CUP"), QStringLiteral("$")},
        {QStringLiteral("CVE"), QStringLiteral("$")}, {QStringLiteral("CZK"), QStringLiteral("Kč")}, {QStringLiteral("DJF"), QStringLiteral("Fdj")},
        {QStringLiteral("DKK"), QStringLiteral("kr")}, {QStringLiteral("DOP"), QStringLiteral("RD$")}, {QStringLiteral("DZD"), QStringLiteral("د.ج.")},
        {QStringLiteral("EGP"), QStringLiteral("ج.م.")}, {QStringLiteral("ERN"), QStringLiteral("Nfk")}, {QStringLiteral("ETB"), QStringLiteral("ብር")},
        {QStringLiteral("EUR"), QStringLiteral("€")}, {QStringLiteral("FJD"), QStringLiteral("$")}, {QStringLiteral("FKP"), QStringLiteral("£")},
        {QStringLiteral("FOK"), QStringLiteral("kr")}, {QStringLiteral("GBP"), QStringLiteral("£")}, {QStringLiteral("GEL"), QStringLiteral("₾")},
        {QStringLiteral("GGP"), QStringLiteral("£")}, {QStringLiteral("GHS"), QStringLiteral("GH₵")}, {QStringLiteral("GIP"), QStringLiteral("£")},
        {QStringLiteral("GMD"), QStringLiteral("D")}, {QStringLiteral("GNF"), QStringLiteral("FG")}, {QStringLiteral("GTQ"), QStringLiteral("Q")},
        {QStringLiteral("GYD"), QStringLiteral("$")}, {QStringLiteral("HKD"), QStringLiteral("HK$")}, {QStringLiteral("HNL"), QStringLiteral("L")},
        {QStringLiteral("HRK"), QStringLiteral("kn")}, {QStringLiteral("HTG"), QStringLiteral("G")}, {QStringLiteral("HUF"), QStringLiteral("Ft")},
        {QStringLiteral("IDR"), QStringLiteral("Rp")}, {QStringLiteral("ILS"), QStringLiteral("₪")}, {QStringLiteral("IMP"), QStringLiteral("£")},
        {QStringLiteral("INR"), QStringLiteral("₹")}, {QStringLiteral("IQD"), QStringLiteral("د.ع.")}, {QStringLiteral("IRR"), QStringLiteral("ریال")},
        {QStringLiteral("ISK"), QStringLiteral("kr")}, {QStringLiteral("JEP"), QStringLiteral("£")}, {QStringLiteral("JMD"), QStringLiteral("J$")},
        {QStringLiteral("JOD"), QStringLiteral("د.أ.")}, {QStringLiteral("JPY"), QStringLiteral("¥")}, {QStringLiteral("KES"), QStringLiteral("Ksh")},
        {QStringLiteral("KGS"), QStringLiteral("сом")}, {QStringLiteral("KHR"), QStringLiteral("៛")}, {QStringLiteral("KID"), QStringLiteral("$")},
        {QStringLiteral("KMF"), QStringLiteral("CF")}, {QStringLiteral("KRW"), QStringLiteral("₩")}, {QStringLiteral("KWD"), QStringLiteral("د.ك.")},
        {QStringLiteral("KYD"), QStringLiteral("$")}, {QStringLiteral("KZT"), QStringLiteral("₸")}, {QStringLiteral("LAK"), QStringLiteral("₭")},
        {QStringLiteral("LBP"), QStringLiteral("ل.ل.")}, {QStringLiteral("LKR"), QStringLiteral("රු.")}, {QStringLiteral("LRD"), QStringLiteral("$")},
        {QStringLiteral("LSL"), QStringLiteral("L")}, {QStringLiteral("LYD"), QStringLiteral("د.ل.")}, {QStringLiteral("MAD"), QStringLiteral("د.م.")},
        {QStringLiteral("MDL"), QStringLiteral("L")}, {QStringLiteral("MGA"), QStringLiteral("Ar")}, {QStringLiteral("MKD"), QStringLiteral("ден.")},
        {QStringLiteral("MMK"), QStringLiteral("K")}, {QStringLiteral("MNT"), QStringLiteral("₮")}, {QStringLiteral("MOP"), QStringLiteral("MOP$")},
        {QStringLiteral("MRU"), QStringLiteral("أ.م.")}, {QStringLiteral("MUR"), QStringLiteral("Rs")}, {QStringLiteral("MVR"), QStringLiteral("Rf")},
        {QStringLiteral("MWK"), QStringLiteral("MK")}, {QStringLiteral("MXN"), QStringLiteral("$")}, {QStringLiteral("MYR"), QStringLiteral("RM")},
        {QStringLiteral("MZN"), QStringLiteral("MTn")}, {QStringLiteral("NAD"), QStringLiteral("$")}, {QStringLiteral("NGN"), QStringLiteral("₦")},
        {QStringLiteral("NIO"), QStringLiteral("C$")}, {QStringLiteral("NOK"), QStringLiteral("kr")}, {QStringLiteral("NPR"), QStringLiteral("नेरू")},
        {QStringLiteral("NZD"), QStringLiteral("NZ$")}, {QStringLiteral("OMR"), QStringLiteral("ر.ع.")}, {QStringLiteral("PAB"), QStringLiteral("B/.")},
        {QStringLiteral("PEN"), QStringLiteral("S/")}, {QStringLiteral("PGK"), QStringLiteral("K")}, {QStringLiteral("PHP"), QStringLiteral("₱")},
        {QStringLiteral("PKR"), QStringLiteral("Rs")}, {QStringLiteral("PLN"), QStringLiteral("zł")}, {QStringLiteral("PYG"), QStringLiteral("Gs.")},
        {QStringLiteral("QAR"), QStringLiteral("ر.ق.")}, {QStringLiteral("RON"), QStringLiteral("lei")}, {QStringLiteral("RSD"), QStringLiteral("дин.")},
        {QStringLiteral("RUB"), QStringLiteral("₽")}, {QStringLiteral("RWF"), QStringLiteral("RF")}, {QStringLiteral("SAR"), QStringLiteral("ر.س.")},
        {QStringLiteral("SBD"), QStringLiteral("$")}, {QStringLiteral("SCR"), QStringLiteral("SR")}, {QStringLiteral("SDG"), QStringLiteral("ج.س.")},
        {QStringLiteral("SEK"), QStringLiteral("kr")}, {QStringLiteral("SGD"), QStringLiteral("$")}, {QStringLiteral("SHP"), QStringLiteral("£")},
        {QStringLiteral("SLE"), QStringLiteral("Le")}, {QStringLiteral("SLL"), QStringLiteral("Le")}, {QStringLiteral("SOS"), QStringLiteral("S")},
        {QStringLiteral("SRD"), QStringLiteral("$")}, {QStringLiteral("SSP"), QStringLiteral("SS£")}, {QStringLiteral("STN"), QStringLiteral("Db")},
        {QStringLiteral("SYP"), QStringLiteral("ل.س.")}, {QStringLiteral("SZL"), QStringLiteral("E")}, {QStringLiteral("THB"), QStringLiteral("฿")},
        {QStringLiteral("TJS"), QStringLiteral("сом.")}, {QStringLiteral("TND"), QStringLiteral("د.ت.")}, {QStringLiteral("TOP"), QStringLiteral("T$")},
        {QStringLiteral("TRY"), QStringLiteral("₺")}, {QStringLiteral("TTD"), QStringLiteral("$")}, {QStringLiteral("TVD"), QStringLiteral("$")},
        {QStringLiteral("TWD"), QStringLiteral("NT$")}, {QStringLiteral("TZS"), QStringLiteral("TSh")}, {QStringLiteral("UAH"), QStringLiteral("₴")},
        {QStringLiteral("UGX"), QStringLiteral("USh")}, {QStringLiteral("USD"), QStringLiteral("$")}, {QStringLiteral("UYU"), QStringLiteral("$U")},
        {QStringLiteral("UZS"), QStringLiteral("сўм")}, {QStringLiteral("VES"), QStringLiteral("Bs.S")}, {QStringLiteral("VND"), QStringLiteral("₫")},
        {QStringLiteral("VUV"), QStringLiteral("VT")}, {QStringLiteral("WST"), QStringLiteral("WS$")}, {QStringLiteral("XAF"), QStringLiteral("FCFA")},
        {QStringLiteral("XCD"), QStringLiteral("EC$")}, {QStringLiteral("XCG"), QStringLiteral("Cg.")}, {QStringLiteral("XOF"), QStringLiteral("F CFA")},
        {QStringLiteral("XPF"), QStringLiteral("FCFP")}, {QStringLiteral("YER"), QStringLiteral("ر.ي.")}, {QStringLiteral("ZAR"), QStringLiteral("R")},
        {QStringLiteral("ZMW"), QStringLiteral("K")}, {QStringLiteral("ZWL"), QStringLiteral("Z$")},
    };
    const QString upper = code.trimmed().toUpper();
    return symbols.value(upper, QStringLiteral("¤"));
}

void Currency::setLocale(const QLocale &locale) {
    if (m_locale == locale)
        return;
    m_locale = locale;
    m_nameCache.clear();
    emit localeChanged();
    emit ratesChanged();
}

QString Currency::name(const QString &code) const {
    const QString upper = code.trimmed().toUpper();
    if (upper.isEmpty())
        return {};
    const auto cached = m_nameCache.constFind(upper);
    if (cached != m_nameCache.constEnd())
        return cached.value();

    QString result;
#ifdef OMACALC_HAVE_ICU
    icu::UnicodeString icuCode = icu::UnicodeString::fromUTF8(upper.toUtf8().constData());
    const QByteArray locale = m_locale.name().toLatin1();
    UErrorCode status = U_ZERO_ERROR;
    int32_t length = 0;
    const UChar *text = ucurr_getName(icuCode.getTerminatedBuffer(), locale.constData(),
                                      UCURR_LONG_NAME, nullptr, &length, &status);
    if (text && length > 0) {
        result = QString::fromUtf16(reinterpret_cast<const char16_t *>(text), length);
        // ICU falls back to the code itself for names it does not know
        // (BTC and friends); showing "BTC BTC" helps nobody.
        if (result == upper)
            result.clear();
    }
#endif
    m_nameCache.insert(upper, result);
    return result;
}

void Currency::retranslate() {
    emit ratesChanged();
}
