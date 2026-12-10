#include "blurbehind.h"
#include <KWindowEffects>
#include <algorithm>
#include <QPainterPath>
#include <QQuickWindow>
#include <QRegion>

BlurBehind::BlurBehind(QObject *parent)
    : QObject(parent)
{
    m_tick.setSingleShot(true);
    m_tick.setInterval(16);
    connect(&m_tick, &QTimer::timeout, this, &BlurBehind::update);
    m_keep.setInterval(1000);
    connect(&m_keep, &QTimer::timeout, this, &BlurBehind::update);
    m_keep.start();
}

BlurBehind::~BlurBehind()
{
    if (m_window)
        KWindowEffects::enableBlurBehind(m_window, false);
}

bool BlurBehind::available() const
{
    return KWindowEffects::isEffectAvailable(KWindowEffects::BlurBehind);
}

void BlurBehind::setTarget(QQuickItem *t)
{
    if (t == m_target)
        return;
    for (const auto &c : std::as_const(m_conns))
        disconnect(c);
    m_conns.clear();
    m_target = t;
    if (t) {
        for (auto sig : {&QQuickItem::xChanged, &QQuickItem::yChanged, &QQuickItem::widthChanged,
                         &QQuickItem::heightChanged, &QQuickItem::visibleChanged, &QQuickItem::opacityChanged})
            m_conns << connect(t, sig, this, &BlurBehind::schedule);
        m_conns << connect(t, &QQuickItem::windowChanged, this, [this] { watchWindow(); });
    }
    watchWindow();
    Q_EMIT targetChanged();
}

void BlurBehind::watchWindow()
{
    QWindow *w = m_target ? m_target->window() : nullptr;
    if (m_window && m_window != w)
        KWindowEffects::enableBlurBehind(m_window, false);
    m_window = w;
    if (w) {
        m_conns << connect(w, &QWindow::visibleChanged, this, &BlurBehind::schedule);
        m_conns << connect(w, &QWindow::widthChanged, this, &BlurBehind::schedule);
        m_conns << connect(w, &QWindow::heightChanged, this, &BlurBehind::schedule);
    }
    schedule();
}

void BlurBehind::setRadius(qreal r)
{
    if (qFuzzyCompare(r, m_radius))
        return;
    m_radius = r;
    schedule();
    Q_EMIT radiusChanged();
}

void BlurBehind::setEnabled(bool e)
{
    if (e == m_enabled)
        return;
    m_enabled = e;
    update();
    Q_EMIT enabledChanged();
}

void BlurBehind::schedule()
{
    if (!m_tick.isActive())
        m_tick.start();
}

void BlurBehind::update()
{
    if (!m_window)
        return;
    const bool on = m_enabled && m_target && m_target->isVisible() && m_target->opacity() > 0.01
                    && m_target->width() > 1 && m_target->height() > 1;
    if (!on) {
        KWindowEffects::enableBlurBehind(m_window, false);
        return;
    }
    // The target's rectangle in window coordinates, with rounded corners.
    const QRectF r = m_target->mapRectToScene(QRectF(0, 0, m_target->width(), m_target->height()));
    const qreal rad = std::min({m_radius, r.width() / 2, r.height() / 2});
    QPainterPath path;
    path.addRoundedRect(r, rad, rad);
    const QRegion region(path.toFillPolygon().toPolygon());
    KWindowEffects::enableBlurBehind(m_window, true, region);
}
