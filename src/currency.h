#pragma once

#include <QDate>
#include <QHash>
#include <QLocale>
#include <QObject>
#include <QString>
#include <QStringList>

class QNetworkAccessManager;
class QNetworkReply;
class QTimer;

// Daily exchange rates from open.er-api.com, cached in QSettings so the
// calculator keeps working offline. All rates are stored as units per USD;
// conversion between any two codes is a ratio, so changing the base currency
// of the API would not change the result.
class Currency : public QObject {
    Q_OBJECT
    Q_PROPERTY(QStringList codes READ codes NOTIFY ratesChanged)
    Q_PROPERTY(QString primaryCode READ primaryCode WRITE setPrimaryCode NOTIFY primaryChanged)
    Q_PROPERTY(QString secondaryCode READ secondaryCode WRITE setSecondaryCode NOTIFY secondaryChanged)
    Q_PROPERTY(double rate READ rate NOTIFY ratesChanged)
    Q_PROPERTY(bool loading READ loading NOTIFY loadingChanged)
    Q_PROPERTY(QString localeName READ localeName NOTIFY localeChanged)

public:
    // Pass false in tests: a calculator starting up must never depend on the
    // network, and the offline fallback rates are enough to exercise maths.
    explicit Currency(bool autoFetch = true, QObject *parent = nullptr);

    QStringList codes() const;
    const QHash<QString, double> &rates() const { return m_rates; }
    QString primaryCode() const { return m_primary; }
    QString secondaryCode() const { return m_secondary; }
    double rate() const;
    bool loading() const { return m_loading; }
    QString localeName() const { return m_locale.name(); }
    void setLocale(const QLocale &locale);

    Q_INVOKABLE void setPrimaryCode(const QString &code);
    Q_INVOKABLE void setSecondaryCode(const QString &code);
    Q_INVOKABLE void swap();
    Q_INVOKABLE void refresh();
    Q_INVOKABLE double convert(double amount, const QString &from, const QString &to) const;
    Q_INVOKABLE QStringList filterCodes(const QString &query) const;
    Q_INVOKABLE QString symbol(const QString &code) const;
    // Localized currency name ("US Dollar", "dólar estadounidense") for the
    // picker; empty when ICU has no name beyond the code itself.
    Q_INVOKABLE QString name(const QString &code) const;
    Q_INVOKABLE void retranslate();

    static double convertWith(double amount, double fromRate, double toRate);
    static bool isStale(const QDate &lastUpdate, const QDate &today);
    static QHash<QString, double> fallbackRates();

signals:
    void ratesChanged();
    void primaryChanged();
    void secondaryChanged();
    void loadingChanged();
    void localeChanged();

private slots:
    void onFinished(QNetworkReply *reply);

private:
    void loadCache();
    void saveCache();
    void maybeRefresh();
    void applyRates(const QHash<QString, double> &rates, const QString &updated);

    QHash<QString, double> m_rates;
    QLocale m_locale = QLocale::system();
    mutable QHash<QString, QString> m_nameCache;
    QString m_primary = QStringLiteral("MXN");
    QString m_secondary = QStringLiteral("USD");
    QString m_updated;
    bool m_loading = false;
    bool m_offline = false;
    QNetworkAccessManager *m_manager = nullptr;
    QTimer *m_dailyCheck = nullptr;
};
