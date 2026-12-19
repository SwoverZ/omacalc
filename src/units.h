#pragma once

#include <QObject>
#include <QString>
#include <QStringList>

// Unit conversion alongside the currency converter. Exactly one kind is
// active at a time: "currency" (the Currency object owns that state) or one
// of the unit categories below. The primary/secondary slots always stay
// inside the active category, so a currency can never be paired with a speed.
class Units : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString mode READ mode WRITE setMode NOTIFY modeChanged)
    Q_PROPERTY(QString primaryUnit READ primaryUnit NOTIFY primaryUnitChanged)
    Q_PROPERTY(QString secondaryUnit READ secondaryUnit NOTIFY secondaryUnitChanged)

public:
    explicit Units(QObject *parent = nullptr);

    QString mode() const { return m_mode; }
    void setMode(const QString &mode);
    QString primaryUnit() const { return m_primary; }
    QString secondaryUnit() const { return m_secondary; }

    Q_INVOKABLE QStringList categoryIds() const;
    Q_INVOKABLE QStringList unitsInCategory(const QString &category) const;
    Q_INVOKABLE QString categoryOf(const QString &unitId) const;
    Q_INVOKABLE QString unitSymbol(const QString &unitId) const;
    Q_INVOKABLE QString unitName(const QString &unitId) const;
    Q_INVOKABLE QStringList filterUnits(const QString &category, const QString &query) const;
    Q_INVOKABLE double convert(double amount, const QString &from, const QString &to) const;
    // Picking a unit also picks an equivalent counterpart next to it in the
    // same category when the other slot held something else (or the same unit).
    Q_INVOKABLE void selectPrimary(const QString &unitId);
    Q_INVOKABLE void selectSecondary(const QString &unitId);
    Q_INVOKABLE void swap();

signals:
    void modeChanged();
    void primaryUnitChanged();
    void secondaryUnitChanged();

private:
    void save() const;
    void resetPairFor(const QString &category);

    QString m_mode = QStringLiteral("currency");
    QString m_primary = QStringLiteral("meter");
    QString m_secondary = QStringLiteral("kilometer");
};
