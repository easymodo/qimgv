#pragma once

#include "gui/customwidgets/overlaywidget.h"
#include <QApplication>
#include <QLabel>
#include <QProgressBar>
#include <QPushButton>
#include <QTimer>
#include <QHBoxLayout>

// Small volume control: [-] [bar] [+] 100%
// Bar spans 0-150. Anything above 100 (boost) is drawn in red.
class VolumeIndicatorOverlay : public OverlayWidget {
    Q_OBJECT
public:
    static constexpr int MAX_VOLUME = 150;

    explicit VolumeIndicatorOverlay(FloatingWidgetContainer *parent = nullptr);

    void setVolume(int volume);
    void show();
    void show(int duration);

signals:
    void volumeUpRequested();
    void volumeDownRequested();

protected:
    virtual void recalculateGeometry();
#if QT_VERSION >= QT_VERSION_CHECK(6, 0, 0)
    void enterEvent(QEnterEvent *event);
#else
    void enterEvent(QEvent *event);
#endif
    void leaveEvent(QEvent *event);

private:
    void restartTimer();

    QHBoxLayout layout;
    QPushButton minusButton, plusButton;
    QProgressBar bar;
    QLabel label;
    QTimer visibilityTimer;
    int hideDelay;
};
