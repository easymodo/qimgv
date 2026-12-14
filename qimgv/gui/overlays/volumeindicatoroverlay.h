#pragma once

#include "gui/customwidgets/overlaywidget.h"
#include <QApplication>
#include <QLabel>
#include <QProgressBar>
#include <QTimer>
#include <QHBoxLayout>

// Small bar (0-100) shown briefly when the volume changes.
class VolumeIndicatorOverlay : public OverlayWidget {
    Q_OBJECT
public:
    explicit VolumeIndicatorOverlay(FloatingWidgetContainer *parent = nullptr);

    void setVolume(int volume);
    void show();
    void show(int duration);

protected:
    virtual void recalculateGeometry();

private:
    QHBoxLayout layout;
    QProgressBar bar;
    QLabel label;
    QTimer visibilityTimer;
};
