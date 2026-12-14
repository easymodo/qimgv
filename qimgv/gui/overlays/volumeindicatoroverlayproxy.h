#pragma once

#include <QObject>
#include "gui/overlays/volumeindicatoroverlay.h"

struct VolumeIndicatorOverlayStateBuffer {
    int volume = 100;
};

// Creates the overlay lazily, on first use.
class VolumeIndicatorOverlayProxy : public QObject {
    Q_OBJECT
public:
    explicit VolumeIndicatorOverlayProxy(FloatingWidgetContainer *parent = nullptr);
    ~VolumeIndicatorOverlayProxy();
    void init();
    void show();
    void show(int duration);
    void hide();
    void setVolume(int volume);

signals:
    void volumeUpRequested();
    void volumeDownRequested();

private:
    FloatingWidgetContainer *container;
    VolumeIndicatorOverlay *overlay;
    VolumeIndicatorOverlayStateBuffer stateBuf;
};
