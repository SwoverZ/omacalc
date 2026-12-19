#pragma once

#include <QFileSystemWatcher>
#include <QObject>
#include <QString>
#include <QStringList>
#include <QVariantMap>

class QSoundEffect;

struct HistoryEntry {
    QString expression;
    QString result;
    QStringList tokens;
};

class Backend : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString expression READ expression NOTIFY calculationChanged)
    Q_PROPERTY(QString display READ display NOTIFY calculationChanged)
    Q_PROPERTY(double value READ value NOTIFY calculationChanged)
    Q_PROPERTY(bool darkMode READ darkMode WRITE setDarkMode NOTIFY darkModeChanged)
    Q_PROPERTY(qreal textScale READ textScale WRITE setTextScale NOTIFY textScaleChanged)
    Q_PROPERTY(QString themeBackground READ themeBackground NOTIFY themeColorsChanged)
    Q_PROPERTY(QString themeForeground READ themeForeground NOTIFY themeColorsChanged)
    Q_PROPERTY(QString themeAccent READ themeAccent NOTIFY themeColorsChanged)
    Q_PROPERTY(QString themeSelection READ themeSelection NOTIFY themeColorsChanged)
    Q_PROPERTY(bool scientific READ scientific WRITE setScientific NOTIFY scientificChanged)
    Q_PROPERTY(bool degrees READ degrees WRITE setDegrees NOTIFY degreesChanged)
    Q_PROPERTY(bool convert READ convert WRITE setConvert NOTIFY convertChanged)
    Q_PROPERTY(QStringList history READ history NOTIFY historyChanged)
    Q_PROPERTY(bool soundMuted READ soundMuted WRITE setSoundMuted NOTIFY soundMutedChanged)

public:
    explicit Backend(QObject *parent = nullptr);

    QString expression() const;
    QString display() const;
    double value() const;

    bool darkMode() const { return m_darkMode; }
    void setDarkMode(bool darkMode);
    qreal textScale() const { return m_textScale; }
    void setTextScale(qreal textScale);
    QString themeBackground() const { return m_themeBackground; }
    QString themeForeground() const { return m_themeForeground; }
    QString themeAccent() const { return m_themeAccent; }
    QString themeSelection() const { return m_themeSelection; }
    bool scientific() const { return m_scientific; }
    void setScientific(bool scientific);
    bool degrees() const { return m_degrees; }
    void setDegrees(bool degrees);
    bool convert() const { return m_convert; }
    void setConvert(bool convert);
    QStringList history() const;
    bool soundMuted() const { return m_soundMuted; }
    void setSoundMuted(bool muted);
    Q_INVOKABLE void playTap();

    static double evaluateTokens(const QStringList &tokens, bool *ok);
    static QString formatNumber(double value);
    static QString groupDigits(const QString &number);
    static double applyFunction(const QString &function, double value, bool degrees, bool *ok);

    Q_INVOKABLE void pressKey(const QString &key);
    Q_INVOKABLE void copyResult() const;
    Q_INVOKABLE void pasteNumber();
    // Walk back through expressions that were equals'd this session.
    Q_INVOKABLE void recallPrevious();
    Q_INVOKABLE void recallAt(int index);
    Q_INVOKABLE void clearHistory();
    Q_INVOKABLE void setValue(double value);
    Q_INVOKABLE QString formatValue(double value) const;
    Q_INVOKABLE QString formatConverted(double value) const;
    // Launch size for the current text scale. Not a live binding: the window
    // reads it once, and a later scale change waits until the next launch.
    Q_INVOKABLE QVariantMap defaultWindowSize() const;
    Q_INVOKABLE void resizeWindow(int width, int height);
    Q_INVOKABLE bool isHyprland() const;

signals:
    void calculationChanged();
    void darkModeChanged();
    void textScaleChanged();
    void themeColorsChanged();
    void scientificChanged();
    void degreesChanged();
    void convertChanged();
    void historyChanged();
    void soundMutedChanged();

private:
    void pressDigit(const QString &digit);
    void pressDecimal();
    void pressOperator(const QString &pretty);
    void pressEquals();
    void pressPercent();
    void pressToggleSign();
    void pressBackspace();
    void pressClear();
    void pressOpenParenthesis();
    void pressCloseParenthesis();
    void pressFunction(const QString &function);
    void pressConstant(double value);
    void pushEntry();
    int openParentheses() const;
    int currentGroupStart() const;
    int closedGroupStart() const;
    bool takeClosedGroup(double *value, QString *shown);

    QString plainDisplay() const;
    QString currentValue() const;
    void beginEditingAfterResult();
    void clearEvaluation();
    static QString prettyExpression(const QStringList &tokens);
    void loadOmarchyTheme();
    void watchOmarchyTheme();
    void discardSavedWindowGeometry();
    void saveHistory();
    void loadHistory();

    QStringList m_tokens;
    QList<HistoryEntry> m_history;
    int m_recallIndex = -1;
    QString m_entry;
    QString m_result;
    double m_resultValue = 0;
    QString m_evaluatedExpression;
    bool m_justEvaluated = false;
    bool m_errored = false;
    // Set when a function or constant wrote the entry: it is a whole value,
    // so typing starts a new number instead of appending to its digits.
    bool m_entryComputed = false;
    bool m_scientific = false;
    bool m_degrees = true;
    bool m_convert = false;
    bool m_soundMuted = false;
    QSoundEffect *m_tap = nullptr;

    bool m_darkMode = true;
    qreal m_textScale = 1.0;
    QString m_themeBackground;
    QString m_themeForeground;
    QString m_themeAccent;
    QString m_themeSelection;
    QFileSystemWatcher m_themeWatcher;
};
