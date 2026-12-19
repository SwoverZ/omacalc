#include "units.h"

#include <QSettings>
#include <cmath>
#include <cstring>

namespace {
// value in a unit reaches the category base as (value - shift) * scale, so
// temperature (the only affine category) fits the same shape as the rest.
struct UnitDef {
    const char *id;
    const char *category;
    const char *abbr;
    const char *name;  // English; the picker wraps it in qsTr()
    double scale;
    double shift;
};

constexpr double kPi = 3.14159265358979323846;
constexpr const char *modeKey = "Units/mode";
constexpr const char *primaryKey = "Units/primary";
constexpr const char *secondaryKey = "Units/secondary";

const char *categories[] = {
    "angle", "area", "data", "energy", "force", "volume", "length",
    "power", "pressure", "speed", "temperature", "time", "weight",
};

const UnitDef units[] = {
    // Angle (base: degree)
    {"degree", "angle", "°", "Degree", 1.0, 0.0},
    {"radian", "angle", "rad", "Radian", 180.0 / kPi, 0.0},
    {"gradian", "angle", "gon", "Gradian", 0.9, 0.0},
    {"turn", "angle", "tr", "Turn", 360.0, 0.0},
    {"arc-minute", "angle", "′", "Arcminute", 1.0 / 60.0, 0.0},
    {"arc-second", "angle", "″", "Arcsecond", 1.0 / 3600.0, 0.0},
    {"milliradian", "angle", "mrad", "Milliradian", 180.0 / (1000.0 * kPi), 0.0},
    // Area (base: square meter)
    {"square-meter", "area", "m²", "Square meter", 1.0, 0.0},
    {"square-kilometer", "area", "km²", "Square kilometer", 1e6, 0.0},
    {"hectare", "area", "ha", "Hectare", 1e4, 0.0},
    {"square-centimeter", "area", "cm²", "Square centimeter", 1e-4, 0.0},
    {"square-millimeter", "area", "mm²", "Square millimeter", 1e-6, 0.0},
    {"square-mile", "area", "mi²", "Square mile", 2589988.110336, 0.0},
    {"acre", "area", "ac", "Acre", 4046.8564224, 0.0},
    {"square-yard", "area", "yd²", "Square yard", 0.83612736, 0.0},
    {"square-foot", "area", "ft²", "Square foot", 0.09290304, 0.0},
    {"square-inch", "area", "in²", "Square inch", 0.00064516, 0.0},
    // Data (base: byte, decimal SI with the binary prefixes alongside)
    {"byte", "data", "B", "Byte", 1.0, 0.0},
    {"bit", "data", "bit", "Bit", 0.125, 0.0},
    {"kilobyte", "data", "KB", "Kilobyte", 1e3, 0.0},
    {"kibibyte", "data", "KiB", "Kibibyte", 1024.0, 0.0},
    {"megabyte", "data", "MB", "Megabyte", 1e6, 0.0},
    {"mebibyte", "data", "MiB", "Mebibyte", 1024.0 * 1024.0, 0.0},
    {"gigabyte", "data", "GB", "Gigabyte", 1e9, 0.0},
    {"gibibyte", "data", "GiB", "Gibibyte", 1024.0 * 1024.0 * 1024.0, 0.0},
    {"terabyte", "data", "TB", "Terabyte", 1e12, 0.0},
    {"tebibyte", "data", "TiB", "Tebibyte", 1024.0 * 1024.0 * 1024.0 * 1024.0, 0.0},
    // Energy (base: joule)
    {"joule", "energy", "J", "Joule", 1.0, 0.0},
    {"kilojoule", "energy", "kJ", "Kilojoule", 1e3, 0.0},
    {"calorie", "energy", "cal", "Calorie", 4.184, 0.0},
    {"kilocalorie", "energy", "kcal", "Kilocalorie", 4184.0, 0.0},
    {"kilowatt-hour", "energy", "kWh", "Kilowatt hour", 3.6e6, 0.0},
    {"british-thermal-unit", "energy", "BTU", "British thermal unit", 1055.05585262, 0.0},
    {"foot-pound", "energy", "ft·lb", "Foot-pound", 1.3558179483314004, 0.0},
    {"electronvolt", "energy", "eV", "Electronvolt", 1.602176634e-19, 0.0},
    // Force (base: newton)
    {"newton", "force", "N", "Newton", 1.0, 0.0},
    {"kilonewton", "force", "kN", "Kilonewton", 1e3, 0.0},
    {"pound-force", "force", "lbf", "Pound-force", 4.4482216152605, 0.0},
    {"kilogram-force", "force", "kgf", "Kilogram-force", 9.80665, 0.0},
    {"dyne", "force", "dyn", "Dyne", 1e-5, 0.0},
    // Volume (base: liter)
    {"liter", "volume", "L", "Liter", 1.0, 0.0},
    {"milliliter", "volume", "mL", "Milliliter", 1e-3, 0.0},
    {"cubic-meter", "volume", "m³", "Cubic meter", 1000.0, 0.0},
    {"cubic-centimeter", "volume", "cm³", "Cubic centimeter", 1e-3, 0.0},
    {"gallon", "volume", "gal", "Gallon", 3.785411784, 0.0},
    {"quart", "volume", "qt", "Quart", 0.946352946, 0.0},
    {"pint", "volume", "pt", "Pint", 0.473176473, 0.0},
    {"fluid-ounce", "volume", "fl oz", "Fluid ounce", 0.0295735295625, 0.0},
    {"cubic-inch", "volume", "in³", "Cubic inch", 0.016387064, 0.0},
    {"cubic-foot", "volume", "ft³", "Cubic foot", 28.316846592, 0.0},
    {"cubic-yard", "volume", "yd³", "Cubic yard", 764.554857984, 0.0},
    // Length (base: meter)
    {"meter", "length", "m", "Meter", 1.0, 0.0},
    {"kilometer", "length", "km", "Kilometer", 1e3, 0.0},
    {"centimeter", "length", "cm", "Centimeter", 1e-2, 0.0},
    {"millimeter", "length", "mm", "Millimeter", 1e-3, 0.0},
    {"micrometer", "length", "µm", "Micrometer", 1e-6, 0.0},
    {"nanometer", "length", "nm", "Nanometer", 1e-9, 0.0},
    {"mile", "length", "mi", "Mile", 1609.344, 0.0},
    {"yard", "length", "yd", "Yard", 0.9144, 0.0},
    {"foot", "length", "ft", "Foot", 0.3048, 0.0},
    {"inch", "length", "in", "Inch", 0.0254, 0.0},
    {"nautical-mile", "length", "nmi", "Nautical mile", 1852.0, 0.0},
    // Power (base: watt)
    {"watt", "power", "W", "Watt", 1.0, 0.0},
    {"kilowatt", "power", "kW", "Kilowatt", 1e3, 0.0},
    {"megawatt", "power", "MW", "Megawatt", 1e6, 0.0},
    {"milliwatt", "power", "mW", "Milliwatt", 1e-3, 0.0},
    {"horsepower", "power", "hp", "Horsepower", 745.699872, 0.0},
    {"british-thermal-unit-per-hour", "power", "BTU/h", "British thermal units per hour", 1055.05585262 / 3600.0, 0.0},
    // Pressure (base: pascal)
    {"pascal", "pressure", "Pa", "Pascal", 1.0, 0.0},
    {"hectopascal", "pressure", "hPa", "Hectopascal", 100.0, 0.0},
    {"kilopascal", "pressure", "kPa", "Kilopascal", 1e3, 0.0},
    {"bar", "pressure", "bar", "Bar", 1e5, 0.0},
    {"millibar", "pressure", "mbar", "Millibar", 100.0, 0.0},
    {"atmosphere", "pressure", "atm", "Atmosphere", 101325.0, 0.0},
    {"pound-force-per-square-inch", "pressure", "psi", "Pound-force per square inch", 6894.757293168, 0.0},
    {"torr", "pressure", "Torr", "Torr", 101325.0 / 760.0, 0.0},
    // Speed (base: meter per second)
    {"kilometer-per-hour", "speed", "km/h", "Kilometers per hour", 1000.0 / 3600.0, 0.0},
    {"meter-per-second", "speed", "m/s", "Meters per second", 1.0, 0.0},
    {"mile-per-hour", "speed", "mph", "Miles per hour", 0.44704, 0.0},
    {"knot", "speed", "kn", "Knots", 1852.0 / 3600.0, 0.0},
    {"foot-per-second", "speed", "ft/s", "Feet per second", 0.3048, 0.0},
    {"centimeter-per-second", "speed", "cm/s", "Centimeters per second", 0.01, 0.0},
    // Temperature (base: celsius)
    {"celsius", "temperature", "°C", "Celsius", 1.0, 0.0},
    {"fahrenheit", "temperature", "°F", "Fahrenheit", 5.0 / 9.0, 32.0},
    {"kelvin", "temperature", "K", "Kelvin", 1.0, 273.15},
    {"rankine", "temperature", "°R", "Rankine", 5.0 / 9.0, 491.67},
    // Time (base: second)
    {"second", "time", "s", "Second", 1.0, 0.0},
    {"minute", "time", "min", "Minute", 60.0, 0.0},
    {"hour", "time", "h", "Hour", 3600.0, 0.0},
    {"day", "time", "d", "Day", 86400.0, 0.0},
    {"week", "time", "wk", "Week", 604800.0, 0.0},
    {"millisecond", "time", "ms", "Millisecond", 1e-3, 0.0},
    {"microsecond", "time", "µs", "Microsecond", 1e-6, 0.0},
    {"nanosecond", "time", "ns", "Nanosecond", 1e-9, 0.0},
    // Weight (base: kilogram)
    {"kilogram", "weight", "kg", "Kilogram", 1.0, 0.0},
    {"gram", "weight", "g", "Gram", 1e-3, 0.0},
    {"milligram", "weight", "mg", "Milligram", 1e-6, 0.0},
    {"microgram", "weight", "µg", "Microgram", 1e-9, 0.0},
    {"metric-ton", "weight", "t", "Metric ton", 1e3, 0.0},
    {"pound", "weight", "lb", "Pound", 0.45359237, 0.0},
    {"ounce", "weight", "oz", "Ounce", 0.028349523125, 0.0},
    {"stone", "weight", "st", "Stone", 6.35029318, 0.0},
    {"short-ton", "weight", "tn", "Short ton", 907.18474, 0.0},
    {"long-ton", "weight", "tn", "Long ton", 1016.0469088, 0.0},
};

const UnitDef *findUnit(const QString &id) {
    for (const UnitDef &def : units) {
        if (id == QLatin1String(def.id))
            return &def;
    }
    return nullptr;
}

bool isCategory(const QString &name) {
    for (const char *category : categories) {
        if (name == QLatin1String(category))
            return true;
    }
    return false;
}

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

QString neighbour(const QString &category, const QString &unitId, int step) {
    const QStringList inCategory = [&category]() {
        QStringList ids;
        for (const UnitDef &def : units) {
            if (category == QLatin1String(def.category))
                ids << QLatin1String(def.id);
        }
        return ids;
    }();
    const int index = inCategory.indexOf(unitId);
    if (index < 0 || inCategory.isEmpty())
        return {};
    const int wrapped = (index + step) % inCategory.size();
    return inCategory.at(wrapped < 0 ? wrapped + inCategory.size() : wrapped);
}
}

Units::Units(QObject *parent) : QObject(parent) {
    QSettings settings;
    const QString savedMode = settings.value(modeKey, m_mode).toString();
    m_primary = settings.value(primaryKey, m_primary).toString();
    m_secondary = settings.value(secondaryKey, m_secondary).toString();
    if (savedMode == QLatin1String("currency")) {
        m_mode = savedMode;
    } else if (isCategory(savedMode)) {
        m_mode = savedMode;
        if (categoryOf(m_primary) != m_mode || categoryOf(m_secondary) != m_mode
            || m_primary == m_secondary)
            resetPairFor(m_mode);
    }
}

void Units::resetPairFor(const QString &category) {
    const QStringList inCategory = unitsInCategory(category);
    if (inCategory.size() < 2)
        return;
    m_primary = inCategory.at(0);
    m_secondary = inCategory.at(1);
}

void Units::save() const {
    QSettings settings;
    settings.setValue(modeKey, m_mode);
    settings.setValue(primaryKey, m_primary);
    settings.setValue(secondaryKey, m_secondary);
    settings.sync();
}

void Units::setMode(const QString &mode) {
    if (mode == QLatin1String("currency")) {
        if (m_mode == mode)
            return;
        m_mode = mode;
    } else {
        if (!isCategory(mode) || m_mode == mode)
            return;
        m_mode = mode;
        if (categoryOf(m_primary) != m_mode || categoryOf(m_secondary) != m_mode
            || m_primary == m_secondary)
            resetPairFor(m_mode);
    }
    save();
    emit modeChanged();
    emit primaryUnitChanged();
    emit secondaryUnitChanged();
}

QStringList Units::categoryIds() const {
    QStringList result;
    for (const char *category : categories)
        result << QLatin1String(category);
    return result;
}

QStringList Units::unitsInCategory(const QString &category) const {
    QStringList result;
    for (const UnitDef &def : units) {
        if (category == QLatin1String(def.category))
            result << QLatin1String(def.id);
    }
    return result;
}

QString Units::categoryOf(const QString &unitId) const {
    const UnitDef *def = findUnit(unitId);
    return def ? QString::fromLatin1(def->category) : QString{};
}

QString Units::unitSymbol(const QString &unitId) const {
    const UnitDef *def = findUnit(unitId);
    return def ? QString::fromUtf8(def->abbr) : QString{};
}

QString Units::unitName(const QString &unitId) const {
    const UnitDef *def = findUnit(unitId);
    return def ? QString::fromLatin1(def->name) : QString{};
}

QStringList Units::filterUnits(const QString &category, const QString &query) const {
    const QString needleAbbr = query.trimmed().toUpper();
    const QString needleName = folded(query.trimmed());
    QStringList result;
    for (const QString &unitId : unitsInCategory(category)) {
        if (needleAbbr.isEmpty() || unitSymbol(unitId).toUpper().startsWith(needleAbbr)
            || folded(unitName(unitId)).contains(needleName)
            || folded(unitId).contains(needleName))
            result << unitId;
    }
    return result;
}

double Units::convert(double amount, const QString &from, const QString &to) const {
    const UnitDef *fromDef = findUnit(from);
    const UnitDef *toDef = findUnit(to);
    if (!fromDef || !toDef || std::strcmp(fromDef->category, toDef->category) != 0
        || !std::isfinite(amount))
        return qQNaN();
    const double base = (amount - fromDef->shift) * fromDef->scale;
    return base / toDef->scale + toDef->shift;
}

void Units::selectPrimary(const QString &unitId) {
    const QString category = categoryOf(unitId);
    if (category.isEmpty())
        return;
    m_mode = category;
    m_primary = unitId;
    // Keep the secondary unit whenever it is already an equivalent of the
    // new primary; only pull in the next equivalent when it is not (another
    // category, or the very unit just picked).
    if (categoryOf(m_secondary) != category || m_secondary == m_primary)
        m_secondary = neighbour(category, unitId, 1);
    save();
    emit modeChanged();
    emit primaryUnitChanged();
    emit secondaryUnitChanged();
}

void Units::selectSecondary(const QString &unitId) {
    const QString category = categoryOf(unitId);
    if (category.isEmpty())
        return;
    m_mode = category;
    m_secondary = unitId;
    if (categoryOf(m_primary) != category || m_primary == m_secondary)
        m_primary = neighbour(category, unitId, -1);
    save();
    emit modeChanged();
    emit primaryUnitChanged();
    emit secondaryUnitChanged();
}

void Units::swap() {
    if (m_mode == QLatin1String("currency") || m_primary == m_secondary)
        return;
    std::swap(m_primary, m_secondary);
    save();
    emit primaryUnitChanged();
    emit secondaryUnitChanged();
}
