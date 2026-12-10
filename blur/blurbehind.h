// BlurBehind: asks the compositor (KWin) to blur what's behind a rounded rectangle of a window.
// This is the same request Plasma's own panels and popups make; widgets can't make it from QML.
#pragma once
#include <QObject>
#include <QPointer>
#include <QQuickItem>
#include <QRectF>
#include <QTimer>
#include <QtQml/qqmlregistration.h>

class BlurBehind : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    // The item whose shape gets the blur (its rectangle in the window, with `radius` corners).
    Q_PROPERTY(QQuickItem *target READ target WRITE setTarget NOTIFY targetChanged)
    Q_PROPERTY(qreal radius READ radius WRITE setRadius NOTIFY radiusChanged)
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY enabledChanged)
    // True when KWin's blur is available (so the QML side can fall back when it isn't).
    Q_PROPERTY(bool available READ available CONSTANT)

public:
    explicit BlurBehind(QObject *parent = nullptr);
    ~BlurBehind() override;

    QQuickItem *target() const { return m_target; }
    void setTarget(QQuickItem *t);
    qreal radius() const { return m_radius; }
    void setRadius(qreal r);
    bool enabled() const { return m_enabled; }
    void setEnabled(bool e);
    bool available() const;

    // Re-send the region now (call after anything moves).
    Q_INVOKABLE void update();

Q_SIGNALS:
    void targetChanged();
    void radiusChanged();
    void enabledChanged();

private:
    void schedule();
    void watchWindow();
    QPointer<QQuickItem> m_target;
    QPointer<QWindow> m_window;
    qreal m_radius = 0;
    bool m_enabled = true;
    QTimer m_tick;      // coalesces updates to one per frame
    QTimer m_keep;      // re-applies periodically: Plasma's dialog/panel code can switch blur off again
    QList<QMetaObject::Connection> m_conns;
};
