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
    static const QHash<QString, QString> symbols = {
        {QStringLiteral("USD"), QStringLiteral("$")}, {QStringLiteral("EUR"), QStringLiteral("€")},
        {QStringLiteral("GBP"), QStringLiteral("£")}, {QStringLiteral("JPY"), QStringLiteral("¥")},
        {QStringLiteral("CNY"), QStringLiteral("¥")}, {QStringLiteral("KRW"), QStringLiteral("₩")},
        {QStringLiteral("INR"), QStringLiteral("₹")}, {QStringLiteral("RUB"), QStringLiteral("₽")},
        {QStringLiteral("BRL"), QStringLiteral("R$")}, {QStringLiteral("MXN"), QStringLiteral("$")},
        {QStringLiteral("CAD"), QStringLiteral("$")}, {QStringLiteral("AUD"), QStringLiteral("$")},
        {QStringLiteral("NZD"), QStringLiteral("$")}, {QStringLiteral("CHF"), QStringLiteral("Fr")},
        {QStringLiteral("SEK"), QStringLiteral("kr")}, {QStringLiteral("NOK"), QStringLiteral("kr")},
        {QStringLiteral("DKK"), QStringLiteral("kr")}, {QStringLiteral("PLN"), QStringLiteral("zł")},
        {QStringLiteral("CZK"), QStringLiteral("Kč")}, {QStringLiteral("HUF"), QStringLiteral("Ft")},
        {QStringLiteral("TRY"), QStringLiteral("₺")}, {QStringLiteral("ZAR"), QStringLiteral("R")},
        {QStringLiteral("ARS"), QStringLiteral("$")}, {QStringLiteral("CLP"), QStringLiteral("$")},
        {QStringLiteral("COP"), QStringLiteral("$")}, {QStringLiteral("PEN"), QStringLiteral("S/")},
        {QStringLiteral("UYU"), QStringLiteral("$U")}, {QStringLiteral("ILS"), QStringLiteral("₪")},
        {QStringLiteral("THB"), QStringLiteral("฿")}, {QStringLiteral("VND"), QStringLiteral("₫")},
        {QStringLiteral("IDR"), QStringLiteral("Rp")}, {QStringLiteral("MYR"), QStringLiteral("RM")},
        {QStringLiteral("PHP"), QStringLiteral("₱")}, {QStringLiteral("SGD"), QStringLiteral("$")},
        {QStringLiteral("HKD"), QStringLiteral("$")}, {QStringLiteral("TWD"), QStringLiteral("NT$")},
        {QStringLiteral("BTC"), QStringLiteral("₿")}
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
